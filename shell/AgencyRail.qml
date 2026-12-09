import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// 左右の端のタブ（HomeHatch のように）。上下のバーの間の端に、タブだけを縦に並べる（帯は描かない）。
// タブに触れると（マウスを乗せると）、その側からドロワーが滑り出て、タブとドロワーの両方から離れると閉じる。
// ピン留め（タブを押す、またはドロワー右上の 󰐃）すると、離れても開いたまま。もう一度押す・× ・Esc で閉じる。
// キーの入力はドロワーを押したときだけドロワーへ（乗せただけでは、使っている窓のキー入力を取らない）。
PanelWindow {
    id: rail
    visible: !Ui.barsHidden // Super+B で一時的に隠す（Ui.barsHidden）
    property string side: "left"
    readonly property bool isLeft: side === "left"
    readonly property var tabs: isLeft ? Tabs.left : Tabs.right
    // この側で開いているタブ（反対側のタブ・ほかの画面のものは数えない）
    readonly property var openTab: Ui.open.startsWith("tab:") && (Ui.screenName === "" || Ui.screenName === (screen?.name ?? ""))
        ? tabs.find(t => t.id === Ui.open.slice(4)) ?? null : null
    readonly property string openId: openTab ? openTab.id : ""

    anchors { top: true; bottom: true; left: isLeft; right: !isLeft }
    implicitWidth: 32
    exclusiveZone: 32
    color: "transparent"
    WlrLayershell.namespace: "theta-rail"

    // ── 開け閉め
    // ピン留め（Ui.pinned）は左右で 1 つ。開くものが変わると外れる
    property string hoverTab: ""       // いまマウスが乗っているタブ
    readonly property bool hovering: hoverTab !== "" || panelHover.hovered

    function show(id) {                // 乗せて開く（ピン留めしない）
        if (openId === id) return;
        Ui.screenName = screen?.name ?? "";
        Ui.open = "tab:" + id;
    }
    function enter(id) {
        hoverTab = id;
        closeT.stop();
        // 検索・START などが開いているとき、ピン留めしているときは、乗せただけでは切り替えない
        if (Ui.open !== "" && !Ui.open.startsWith("tab:")) return;
        if (Ui.pinned && Ui.open.startsWith("tab:")) return;
        openT.target = id;
        openT.interval = openId !== "" ? 60 : 160;   // 通りがかりで開かないよう少し待つ（開いていれば すぐ切り替え）
        openT.restart();
    }
    function leave(id) {
        if (hoverTab === id) hoverTab = "";
        openT.stop();
        closeT.restart();
    }
    function click(id) {
        openT.stop();
        if (openId === id) {
            if (Ui.pinned) Ui.close(); else Ui.pinned = true;
        } else {
            Ui.screenName = screen?.name ?? "";
            Ui.open = "tab:" + id;
            Ui.pinned = true;                // 押して開いたものはピン留め
        }
    }
    Timer { id: openT; property string target: ""; onTriggered: if (rail.hoverTab === target) rail.show(target) }
    Timer { id: closeT; interval: 380; onTriggered: if (!Ui.pinned && !rail.hovering && rail.openTab !== null) Ui.close() }

    readonly property color gold: Theme.accent
    readonly property color goldDim: Qt.rgba(gold.r, gold.g, gold.b, 0.45)

    // 帯は描かない（背景の地図やベルベットの上に、タブだけが並ぶ）。場所は確保しておき、窓がタブに重ならないようにする
    // 帯の何もないところ：右クリックでタブを足す・取り込むなど
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: m => menu.openAt("", m.y)
    }
    // タブが多くて縦に入りきらないとき（GPD などの小さい画面）は、名前を隠してアイコンだけにする
    FontMetrics { id: fm; font { family: Theme.mono; pixelSize: 11; letterSpacing: 2 } }
    readonly property bool compact: {
        let h = 14 + 14;
        for (const t of tabs) h += fm.advanceWidth(t.label ?? t.id) + 44 + 6;
        return h > height;
    }
    Column {
        id: tabCol
        y: 14
        width: parent.width
        spacing: 6
        Repeater {
            model: rail.tabs
            delegate: MouseArea {
                id: tab
                required property var modelData
                readonly property bool cur: rail.openId === modelData.id
                width: rail.width; height: rail.compact ? 34 : label.implicitWidth + 44
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: m => {
                    if (m.button === Qt.RightButton) menu.openAt(modelData.id, tab.y + tabCol.y + m.y);
                    else rail.click(modelData.id);
                }
                onContainsMouseChanged: containsMouse ? rail.enter(modelData.id) : rail.leave(modelData.id)
                Chamfer {
                    x: rail.isLeft ? 2 : 4; width: parent.width - 6; height: parent.height
                    cut: 7; tl: !rail.isLeft; bl: !rail.isLeft; tr: rail.isLeft; br: rail.isLeft
                    fill: tab.cur ? rail.gold : tab.containsMouse ? Qt.rgba(rail.gold.r, rail.gold.g, rail.gold.b, 0.14) : Qt.rgba(0.03, 0.08, 0.2, 0.9)
                    stroke: tab.cur ? rail.gold : rail.goldDim
                    strokeWidth: 1
                }
                Text {
                    anchors { horizontalCenter: parent.horizontalCenter; horizontalCenterOffset: rail.isLeft ? -1 : 1; top: parent.top; topMargin: 8 }
                    text: tab.modelData.icon ?? "󰓩"
                    color: tab.cur ? Theme.onAccent : rail.gold
                    font { family: "JetBrainsMono Nerd Font"; pixelSize: 15 }
                }
                // 名前は縦書き（左は下から上、右は上から下）
                Text {
                    id: label
                    visible: !rail.compact
                    anchors { centerIn: parent; verticalCenterOffset: 10; horizontalCenterOffset: rail.isLeft ? -1 : 1 }
                    rotation: rail.isLeft ? -90 : 90
                    text: tab.modelData.label ?? tab.modelData.id
                    color: tab.cur ? Theme.onAccent : Theme.fg
                    font { family: Theme.mono; pixelSize: 11; letterSpacing: 2 }
                }
            }
        }
    }

    // ── ドロワー（帯の内側から滑り出る）
    PanelWindow {
        id: drawer
        screen: rail.screen
        readonly property var tab: rail.openTab
        property var shownTab: null
        onTabChanged: if (tab) shownTab = tab
        visible: tab !== null || slide.running
        anchors { top: true; bottom: true; left: rail.isLeft; right: !rail.isLeft }
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 0
        implicitWidth: (shownTab?.width ?? 420) + 12
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "theta-drawer"
        WlrLayershell.keyboardFocus: tab !== null ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None   // 押したらキー（Space でのぞく・Esc で閉じる）をここへ
        mask: Region { item: panel }

        Item {
            id: panel
            width: w0
            height: parent.height - 16
            y: 8
            readonly property int w0: drawer.shownTab?.width ?? 420
            x: drawer.tab !== null ? (rail.isLeft ? 4 : 8) : (rail.isLeft ? -w0 - 8 : w0 + 20)
            Behavior on x { NumberAnimation { id: slide; duration: 200; easing.type: Easing.OutCubic } }
            // 引き出すとき：画面の端を軸に、少し開いた扉のような角度から正面へ
            property real open: drawer.tab !== null ? 1 : 0
            Behavior on open { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            transform: Rotation {
                origin.x: rail.isLeft ? 0 : panel.width; origin.y: panel.height / 2
                axis { x: 0; y: 1; z: 0 }
                angle: (1 - panel.open) * (rail.isLeft ? 28 : -28)
            }
            focus: true
            Keys.onEscapePressed: Ui.close()
            HoverHandler {
                id: panelHover
                onHoveredChanged: hovered ? closeT.stop() : closeT.restart()
            }

            Chamfer {
                anchors.fill: parent; cut: 14; double: true
                tl: !rail.isLeft; bl: !rail.isLeft; tr: rail.isLeft; br: rail.isLeft
                fill: Theme.glass
            }

            // 見出し
            Row {
                x: 18; y: 12
                spacing: 10
                Text { text: drawer.shownTab?.icon ?? ""; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 18 } anchors.verticalCenter: parent.verticalCenter }
                Text { text: drawer.shownTab?.label ?? ""; color: Theme.accent; font { family: Theme.display; pixelSize: 19; letterSpacing: 2 } anchors.verticalCenter: parent.verticalCenter }
            }
            // 右上：ピン留め・閉じる
            Row {
                anchors { right: parent.right; rightMargin: 14 }
                y: 10
                spacing: 4
                component HeadBtn: MouseArea {
                    id: hb
                    property string glyph
                    property bool on: false
                    width: 28; height: 26
                    hoverEnabled: true
                    Rectangle {
                        anchors.fill: parent; radius: 3
                        color: hb.on ? Theme.accent : hb.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18) : "transparent"
                        border.width: 1; border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, hb.on ? 1 : 0.45)
                    }
                    Text { anchors.centerIn: parent; text: hb.glyph; color: hb.on ? Theme.onAccent : Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 14 } }
                }
                HeadBtn { glyph: Ui.pinned ? "󰐃" : "󰤱"; on: Ui.pinned; onClicked: Ui.pinned = !Ui.pinned }
                HeadBtn { glyph: "󰅖"; onClicked: Ui.close() }
            }
            Rectangle { x: 16; y: 44; width: parent.width - 32; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4) }

            // 中身：全幅か半分を並べる。高さを決めていない最後の中身が残りいっぱい
            Flow {
                id: flow
                x: 14; y: 54
                width: parent.width - 28
                height: parent.height - 66
                spacing: 10
                Repeater {
                    model: drawer.shownTab?.items ?? []
                    delegate: Item {
                        id: cell
                        required property var modelData
                        required property int index
                        readonly property bool half: modelData.size === "half"
                        readonly property real fixedAbove: {
                            let h = 0;
                            const items = drawer.shownTab?.items ?? [];
                            for (let i = 0; i < index; i++) if (items[i].size !== "half" || i % 2 === 1) h += (items[i].height ?? 200) + flow.spacing;
                            return h;
                        }
                        width: half ? (flow.width - flow.spacing) / 2 : flow.width
                        height: modelData.height ?? Math.max(160, flow.height - fixedAbove)
                        Loader {
                            anchors.fill: parent
                            active: drawer.tab !== null || slide.running
                            source: ({ folder: "DrawerFolder.qml", clock: "DrawerClock.qml", clipboard: "DrawerClip.qml", web: "DrawerWeb.qml",
                                       calendar: "DrawerCalendar.qml", mail: "DrawerMail.qml", apps: "DrawerApps.qml",
                                       people: "DrawerPeople.qml", notices: "DrawerNotices.qml",
                                       drives: "DrawerDrives.qml", bookmarks: "DrawerBookmarks.qml" })[cell.modelData.type] ?? ""
                            onLoaded: item.conf = cell.modelData
                        }
                    }
                }
            }
        }
    }

    // ── 右クリックの編集メニュー（タブの上なら そのタブの操作＋足す、何もないところなら 足すだけ）
    PopupWindow {
        id: menu
        property string target: ""
        property real at: 0
        function openAt(id, y) { Ui.close(); target = id; at = y; visible = true; }
        anchor.window: rail
        anchor.rect.x: rail.isLeft ? rail.width + 4 : -implicitWidth - 4
        anchor.rect.y: Math.max(8, Math.min(at - 12, rail.height - implicitHeight - 8))
        implicitWidth: 240
        implicitHeight: menuCol.implicitHeight + 16
        color: "transparent"
        visible: false

        readonly property var tab: target !== "" ? Tabs.find(target) : null
        readonly property string other: rail.isLeft ? "RIGHT" : "LEFT"
        readonly property var entries: {
            const e = [];
            if (tab) {
                e.push({ head: (tab.label ?? tab.id) });
                e.push({ glyph: "󰁝", text: "MOVE UP", act: () => Tabs.move(target, -1) });
                e.push({ glyph: "󰁅", text: "MOVE DOWN", act: () => Tabs.move(target, 1) });
                e.push({ glyph: rail.isLeft ? "󰁔" : "󰁍", text: "MOVE TO " + other + " EDGE", act: () => Tabs.flip(target) });
                e.push({ glyph: "󰑕", text: "RENAME…", act: () => { renameP.target = target; renameP.running = true; } });
                e.push({ glyph: "󰁔", text: "WIDER", act: () => Tabs.resize(target, 60) });
                e.push({ glyph: "󰁍", text: "NARROWER", act: () => Tabs.resize(target, -60) });
                e.push({ glyph: "󰆴", text: "REMOVE", act: () => Tabs.remove(target) });
            }
            e.push({ head: "ADD TO THIS EDGE" });
            e.push({ glyph: "󰉋", text: "FOLDER…", act: () => { folderP.running = true; } });
            e.push({ glyph: "󰀻", text: "APPS OF A GENRE…", act: () => { genreP.running = true; } });
            e.push({ glyph: "󰍹", text: "DESKTOP", act: () => Tabs.add(rail.side, "desktop") });
            e.push({ glyph: "󰋊", text: "COMPUTER (DRIVES)", act: () => Tabs.add(rail.side, "computer") });
            e.push({ glyph: "󰃀", text: "BOOKMARKS", act: () => Tabs.add(rail.side, "bookmarks") });
            e.push({ glyph: "󰀎", text: "PEOPLE", act: () => Tabs.add(rail.side, "people") });
            e.push({ glyph: "󰂚", text: "NOTICES", act: () => Tabs.add(rail.side, "notices") });
            e.push({ glyph: "󰃭", text: "TODAY (AGENDA + MAIL)", act: () => Tabs.add(rail.side, "today") });
            e.push({ glyph: "󰸗", text: "CALENDAR (MONTH)", act: () => Tabs.add(rail.side, "calendar") });
            e.push({ glyph: "󰇮", text: "MAIL", act: () => Tabs.add(rail.side, "mail") });
            e.push({ glyph: "󰔛", text: "TIMER", act: () => Tabs.add(rail.side, "timer") });
            e.push({ glyph: "󰅌", text: "CLIPBOARD", act: () => Tabs.add(rail.side, "clipboard") });
            e.push({ glyph: "󰖟", text: "WEB", act: () => Tabs.add(rail.side, "web") });
            e.push({ head: "ALL TABS" });
            e.push({ glyph: "󰋺", text: "IMPORT FROM DESKHATCH…", act: () => Quickshell.execDetached(["theta-theme", "tabs-import"]) });
            e.push({ glyph: "󰷈", text: "EDIT tabs.json", act: () => Quickshell.execDetached(["xdg-open", Tabs.file]) });
            e.push({ glyph: "󰦛", text: "RESET TO DEFAULT", act: () => Tabs.reset() });
            return e;
        }

        Chamfer { anchors.fill: parent; cut: 10; fill: Theme.glass; stroke: rail.goldDim; strokeWidth: 1 }
        Column {
            id: menuCol
            x: 8; y: 8
            width: parent.width - 16
            Repeater {
                model: menu.entries
                delegate: MouseArea {
                    id: mi
                    required property var modelData
                    width: menuCol.width
                    height: modelData.head ? 26 : 28
                    enabled: !modelData.head
                    hoverEnabled: true
                    onClicked: { menu.visible = false; modelData.act(); }
                    Rectangle { anchors.fill: parent; visible: mi.containsMouse; color: Qt.rgba(rail.gold.r, rail.gold.g, rail.gold.b, 0.16) }
                    Text {
                        visible: !!mi.modelData.head
                        anchors { left: parent.left; leftMargin: 6; bottom: parent.bottom; bottomMargin: 4 }
                        width: parent.width - 12; elide: Text.ElideRight
                        text: (mi.modelData.head ?? "").toUpperCase()
                        color: rail.gold
                        font { family: Theme.mono; pixelSize: 10; letterSpacing: 2 }
                    }
                    Row {
                        visible: !mi.modelData.head
                        anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                        spacing: 10
                        Text { width: 16; text: mi.modelData.glyph ?? ""; color: rail.gold; font { family: "JetBrainsMono Nerd Font"; pixelSize: 13 } }
                        Text { text: mi.modelData.text ?? ""; color: Theme.fg; font { family: Theme.mono; pixelSize: 11; letterSpacing: 1 } }
                    }
                }
            }
        }
    }
    HyprlandFocusGrab {
        active: menu.visible
        windows: [rail, menu]
        onCleared: menu.visible = false
    }
    // 名前とフォルダは、小さな入力窓（zenity）で聞く
    Process {
        id: renameP
        property string target: ""
        command: ["zenity", "--entry", "--title=Rename tab", "--text=New name", "--entry-text=" + (Tabs.find(target)?.label ?? "")]
        stdout: StdioCollector { onStreamFinished: Tabs.rename(renameP.target, text.trim()) }
    }
    Process {
        id: genreP
        command: ["zenity", "--list", "--title=Genre", "--column=ジャンル"].concat(Genres.genres)
        stdout: StdioCollector { onStreamFinished: { const g = text.trim(); if (g) Tabs.add(rail.side, "genre", g); } }
    }
    Process {
        id: folderP
        command: ["zenity", "--file-selection", "--directory", "--title=Folder for the new tab"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p === "") return;
                const home = Quickshell.env("HOME") ?? "";
                Tabs.add(rail.side, "folder", p.startsWith(home) ? "~" + p.slice(home.length) : p);
            }
        }
    }

}
