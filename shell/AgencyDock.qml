import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland

// SECURED の下のバー。上のバーと対になる形（中央が上へ張り出す）で画面を挟む。
//   左　：START（全アプリ）と DESK（ミッションコントロール。今のデスクトップの番号と、窓のあるデスクトップの点）
//   中央：ドック … よく使うアプリ（ピン留め）と、開いているアプリ。開いているものには下に印
//         押す＝その窓へ（同じアプリが複数なら順に）／開いていなければ起動。中クリック＝もう 1 つ起動
//         右クリック＝メニュー（閉じる・ピン留めの付け外し・もう 1 つ開く）。ピン留めは ~/.config/theta/dock.json
//   右　：通知のベル（押す＝一覧／右クリック＝通知を止める。届いた数を出す）。常駐アプリは上のバーの右へ移した
PanelWindow {
    id: dock
    visible: !Ui.barsHidden // Super+B で一時的に隠す（Ui.barsHidden）
    anchors { bottom: true; left: true; right: true }
    implicitHeight: 58
    exclusiveZone: 46
    color: "transparent"
    WlrLayershell.namespace: "theta-dock"

    readonly property color gold: Theme.accent
    readonly property color goldDim: Qt.rgba(gold.r, gold.g, gold.b, 0.45)
    readonly property int band: 44
    readonly property int iconSize: 30
    readonly property int cell: 44
    readonly property real tw: Math.max(Ui.tabW * 0.6, items.length * cell + 40)
    readonly property real x0: (width - tw) / 2
    readonly property real top: height - band   // 帯の上端

    // ── ピン留め
    readonly property var defaultPins: ["google-chrome", "kitty", "theta-mail", "org.gnome.Nautilus", "code", "steam"]
    property var pins: defaultPins
    FileView {
        id: pinFile
        path: (Quickshell.env("HOME") ?? "") + "/.config/theta/dock.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { const p = JSON.parse(text()); if (Array.isArray(p.pins)) dock.pins = p.pins; } catch (e) {} }
    }
    function togglePin(id) {
        const p = pins.slice();
        const i = p.indexOf(id);
        if (i >= 0) p.splice(i, 1); else p.push(id);
        pins = p;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"', "sh", pinFile.path, JSON.stringify({ pins: p }, null, 2)]);
    }

    // ── 並べるもの：ピン留め（順番どおり）＋開いているがピン留めしていないアプリ
    function keyOf(s) { return (s || "").toLowerCase().replace(/\.desktop$/, ""); }
    function matches(e, appId) {
        const a = keyOf(appId);
        return a !== "" && (keyOf(e.id) === a || keyOf(e.startupClass) === a || keyOf(e.id).endsWith("." + a));
    }
    readonly property var items: {
        const apps = DesktopEntries.applications.values; // 変化を追うため
        const wins = ToplevelManager.toplevels.values;
        const out = [];
        for (const id of pins) {
            const e = DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id);
            if (!e) continue;
            out.push({ id: id, entry: e, pinned: true, wins: wins.filter(w => matches(e, w.appId)) });
        }
        for (const w of wins) {
            if (out.some(it => it.wins.includes(w))) continue;
            const e = DesktopEntries.heuristicLookup(w.appId);
            const id = e ? e.id : w.appId;
            const it = out.find(o => o.id === id);
            if (it) it.wins.push(w);
            else out.push({ id: id, entry: e, pinned: false, wins: [w] });
        }
        return out;
    }

    // ── 帯と、中央の張り出し
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: dock.band
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.015, 0.035, 0.09, Theme.a(0.96)) }
            GradientStop { position: 1; color: Qt.rgba(0.005, 0.015, 0.045, Theme.a(0.98)) }
        }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Qt.rgba(0.015, 0.035, 0.09, Theme.a(0.98))
            strokeColor: dock.gold
            strokeWidth: 1.5
            startX: 0; startY: dock.top
            PathLine { x: dock.x0 - Ui.slope; y: dock.top }
            PathLine { x: dock.x0; y: dock.top - 10 }
            PathLine { x: dock.x0 + dock.tw; y: dock.top - 10 }
            PathLine { x: dock.x0 + dock.tw + Ui.slope; y: dock.top }
            PathLine { x: dock.width; y: dock.top }
        }
        // バーガンディの縁（金の線のすぐ内側。張り出しにも沿う）
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.trim
            strokeWidth: 2
            startX: 0; startY: dock.top + 4
            PathLine { x: dock.x0 - Ui.slope - 1.5; y: dock.top + 4 }
            PathLine { x: dock.x0 - 1.5; y: dock.top - 6 }
            PathLine { x: dock.x0 + dock.tw + 1.5; y: dock.top - 6 }
            PathLine { x: dock.x0 + dock.tw + Ui.slope + 1.5; y: dock.top + 4 }
            PathLine { x: dock.width; y: dock.top + 4 }
        }
    }

    // ── 左：ワークスペース
    readonly property int focusedWs: Hyprland.focusedWorkspace?.id ?? 1
    readonly property var occupied: Hyprland.workspaces.values.filter(w => w.toplevels.values.length > 0).map(w => w.id)
    readonly property var wsIds: {
        const ids = [1, 2, 3, 4, 5];
        for (const w of Hyprland.workspaces.values)
            if (w.id > 0 && !ids.includes(w.id)) ids.push(w.id);
        return ids.sort((a, b) => a - b);
    }
    MouseArea {
        id: startBtn
        // START：文字は置かず、紋章（カドゥケウス）を置く。バーから少しはみ出すくらいの大きさ
        anchors { left: parent.left; leftMargin: 12; bottom: parent.bottom; bottomMargin: 3 }
        width: 40; height: 40
        hoverEnabled: true
        // 長押し＝声でアプリを起動（押し続けなくてよい。言い終わると自動で止まる）
        pressAndHoldInterval: 450
        onPressAndHold: { if (!Ui.isOpen("start", dock.screen)) Ui.toggle("start", dock.screen); Voice.start(); }
        onClicked: Ui.toggle("start", dock.screen)
        readonly property bool on: Ui.isOpen("start", dock.screen)
        // 開いている・乗せているときは、後ろに金の光
        Rectangle {
            anchors.centerIn: parent
            width: parent.width + 10; height: width; radius: width / 2
            color: "transparent"
            border { width: startBtn.on ? 2 : 1; color: Qt.rgba(dock.gold.r, dock.gold.g, dock.gold.b, startBtn.on ? 0.9 : startBtn.containsMouse ? 0.5 : 0) }
            Behavior on border.color { ColorAnimation { duration: 140 } }
        }
        Image {
            anchors.fill: parent
            source: Qt.resolvedUrl("images/seal.png")
            sourceSize: Qt.size(128, 128)
            smooth: true; mipmap: true
            scale: startBtn.pressed ? 0.94 : startBtn.containsMouse ? 1.08 : 1
            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }
    }
    Rectangle { anchors { left: startBtn.right; leftMargin: 10; verticalCenter: startBtn.verticalCenter } width: 1; height: 18; color: dock.goldDim }
    // ミッションコントロールの入り口：今のデスクトップの番号と、窓のあるデスクトップの印（点）
    //   押す＝ミッションコントロール（窓を並べる・デスクトップを選ぶ）、ホイール＝隣のデスクトップへ
    MouseArea {
        id: deskBtn
        anchors { left: startBtn.right; leftMargin: 21; bottom: parent.bottom; bottomMargin: 9 }
        width: deskRow.implicitWidth + 22; height: 26
        hoverEnabled: true
        readonly property bool on: Ui.isOpen("overview", dock.screen)
        // Niri のセッションでは、Niri の概観を開く
        onClicked: Quickshell.env("NIRI_SOCKET") ? Quickshell.execDetached(["niri", "msg", "action", "toggle-overview"]) : Ui.toggle("overview", dock.screen)
        onWheel: w => Hyprland.dispatch("workspace " + (w.angleDelta.y > 0 ? "e-1" : "e+1"))
        Chamfer {
            anchors.fill: parent; cut: 7
            fill: deskBtn.on ? dock.gold : deskBtn.containsMouse ? Qt.rgba(dock.gold.r, dock.gold.g, dock.gold.b, 0.18) : "transparent"
            stroke: dock.goldDim; strokeWidth: 1
        }
        Row {
            id: deskRow
            anchors.centerIn: parent
            spacing: 7
            Text { text: "󰕰"; color: deskBtn.on ? Theme.onAccent : dock.gold; font { family: "JetBrainsMono Nerd Font"; pixelSize: 14 } anchors.verticalCenter: parent.verticalCenter }
            Text { text: "DESK " + dock.focusedWs; color: deskBtn.on ? Theme.onAccent : Theme.fg; font { family: Theme.display; pixelSize: 15; letterSpacing: 2 } anchors.verticalCenter: parent.verticalCenter }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Repeater {
                    model: dock.wsIds.filter(id => id === dock.focusedWs || dock.occupied.includes(id))
                    delegate: Rectangle {
                        required property int modelData
                        width: 5; height: 5; radius: 1
                        color: modelData === dock.focusedWs ? (deskBtn.on ? Theme.onAccent : dock.gold) : "transparent"
                        border.color: deskBtn.on ? Theme.onAccent : dock.gold; border.width: 1
                    }
                }
            }
        }
    }

    // ── 中央：ドック
    Row {
        id: icons
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
        Repeater {
            model: dock.items
            delegate: MouseArea {
                id: cellArea
                required property var modelData
                readonly property bool running: modelData.wins.length > 0
                readonly property bool active: modelData.wins.some(w => w.activated)
                readonly property string iconPath: modelData.entry ? Theme.icon(modelData.entry.icon, true) : ""
                width: dock.cell; height: dock.cell
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                onClicked: mouse => {
                    const it = modelData;
                    if (mouse.button === Qt.RightButton) { dock.openMenu(it, cellArea); return; }
                    if (mouse.button === Qt.MiddleButton || it.wins.length === 0) { if (it.entry) it.entry.execute(); return; }
                    // 開いている窓へ。すでにその窓にいるなら、同じアプリの次の窓へ
                    const i = it.wins.findIndex(w => w.activated);
                    it.wins[(i + 1) % it.wins.length].activate();
                }
                Rectangle {
                    anchors.fill: parent; anchors.margins: 2
                    color: cellArea.containsMouse ? Qt.rgba(dock.gold.r, dock.gold.g, dock.gold.b, 0.12) : "transparent"
                }
                IconImage {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -2
                    implicitSize: dock.iconSize
                    visible: cellArea.iconPath !== ""
                    source: cellArea.iconPath
                    scale: cellArea.containsMouse ? 1.12 : 1
                    Behavior on scale { NumberAnimation { duration: 120 } }
                }
                Text {
                    anchors.centerIn: parent
                    visible: cellArea.iconPath === ""
                    text: (modelData.entry ? modelData.entry.name : modelData.id).slice(0, 2).toUpperCase()
                    color: dock.gold
                    font { family: Theme.display; pixelSize: 16 }
                }
                // 開いている印（今の窓なら長く明るく）。窓が複数なら点を並べる
                Row {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 1 }
                    spacing: 3
                    visible: cellArea.running
                    Repeater {
                        model: Math.min(3, cellArea.modelData.wins.length)
                        delegate: Rectangle {
                            width: cellArea.active ? 12 : 4; height: 2
                            color: cellArea.active ? dock.gold : dock.goldDim
                        }
                    }
                }
                // 名前（触れている間だけ、張り出しの上に）
                Text {
                    visible: cellArea.containsMouse
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.top; bottomMargin: 8 }
                    text: (modelData.entry ? modelData.entry.name : modelData.id) + "  ·  RIGHT-CLICK FOR MENU"
                    color: Theme.fg
                    style: Text.Outline; styleColor: "#000814"
                    font { family: Theme.mono; pixelSize: 12; letterSpacing: 1 }
                }
            }
        }
    }

    // ── 右：常駐アプリと通知
    Row {
        anchors { right: parent.right; rightMargin: 16; bottom: parent.bottom; bottomMargin: 13 }
        spacing: 14
        // キーの一覧（Super+/ でも）
        MouseArea {
            width: 22; height: 22
            anchors.verticalCenter: parent.verticalCenter
            hoverEnabled: true
            onClicked: Ui.toggle("keys", dock.screen)
            Text {
                anchors.centerIn: parent
                text: "󰌌"
                color: parent.containsMouse || Ui.open === "keys" ? Theme.highlight : dock.gold
                font { family: "JetBrainsMono Nerd Font"; pixelSize: 17 }
            }
        }
        MouseArea {
            id: bell
            width: 34; height: 22
            anchors.verticalCenter: parent.verticalCenter
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Notes.quiet = !Notes.quiet;
                else Ui.toggle("notes", dock.screen);
            }
            Text {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                text: Notes.quiet ? "󰂛" : Notes.unseen > 0 ? "󰂞" : "󰂚"
                color: Notes.quiet ? Theme.faint : dock.gold
                font { family: "JetBrainsMono Nerd Font"; pixelSize: 17 }
            }
            Text {
                anchors { left: parent.left; leftMargin: 17; top: parent.top; topMargin: -3 }
                visible: Notes.unseen > 0
                text: Notes.unseen > 99 ? "99+" : Notes.unseen
                color: Theme.fg
                font { family: Theme.mono; pixelSize: 10 }
            }
        }
    }

    // ── 開くもの
    // ── アイコンの右クリックのメニュー（閉じる・ピン留め・もう 1 つ開く）
    property var menuItem: null
    function openMenu(it, cell) {
        Ui.close();
        const p = cell.mapToItem(null, cell.width / 2, 0);
        dockMenu.cx = p.x;
        menuItem = it;
    }
    PanelWindow {
        id: dockMenu
        property real cx: 0
        screen: dock.screen
        visible: dock.menuItem !== null
        anchors { bottom: true; left: true }
        margins { bottom: dock.band + 14; left: Math.max(8, cx - implicitWidth / 2) }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "theta-dock-menu"
        implicitWidth: 230
        implicitHeight: menuCol.implicitHeight + 16
        color: "transparent"
        readonly property var it: dock.menuItem
        readonly property var wins: it ? it.wins : []
        readonly property var current: wins.find(w => w.activated) ?? wins[0] ?? null
        readonly property var actions: {
            const a = [];
            if (!it) return a;
            if (wins.length === 1) a.push({ label: "閉じる", icon: "󰅖", run: () => wins[0].close() });
            if (wins.length > 1) {
                a.push({ label: "この窓を閉じる", icon: "󰅖", run: () => current.close() });
                a.push({ label: "すべて閉じる（" + wins.length + "）", icon: "󰅙", run: () => wins.forEach(w => w.close()) });
            }
            if (it.entry) {
                a.push({ label: it.pinned ? "ピン留めを外す" : "ピン留めする", icon: it.pinned ? "󰐄" : "󰐃", run: () => dock.togglePin(it.id) });
                a.push({ label: wins.length ? "もう 1 つ開く" : "開く", icon: "󰐕", run: () => it.entry.execute() });
            }
            return a;
        }
        Chamfer {
            anchors.fill: parent; cut: 8; double: true
            fill: Theme.glass
        }
        Column {
            id: menuCol
            x: 8; y: 8; width: parent.width - 16
            Text {
                width: parent.width; height: 26
                verticalAlignment: Text.AlignVCenter
                leftPadding: 8
                elide: Text.ElideRight
                text: dockMenu.it ? (dockMenu.it.entry ? dockMenu.it.entry.name : dockMenu.it.id).toUpperCase() : ""
                color: dock.gold
                font { family: Theme.display; pixelSize: 14; letterSpacing: 2 }
            }
            Repeater {
                model: dockMenu.actions
                delegate: MouseArea {
                    id: row
                    required property var modelData
                    width: menuCol.width; height: 32
                    hoverEnabled: true
                    onClicked: { const f = modelData.run; dock.menuItem = null; f(); }
                    Rectangle { anchors.fill: parent; color: row.containsMouse ? Qt.rgba(dock.gold.r, dock.gold.g, dock.gold.b, 0.16) : "transparent" }
                    Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.icon; color: dock.gold
                        font { family: "JetBrainsMono Nerd Font"; pixelSize: 15 } }
                    Text { x: 36; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.label; color: Theme.fg
                        font { family: Theme.ui; pixelSize: 14 } }
                }
            }
        }
    }
    HyprlandFocusGrab {
        active: dockMenu.visible
        windows: [dockMenu]
        onCleared: dock.menuItem = null
    }
    Connections {
        target: Ui
        function onOpenChanged() { if (Ui.open !== "") dock.menuItem = null; }
    }

    AgencyStart { id: start; screen: dock.screen; screenName: dock.screen?.name ?? ""; dock: dock }
    AgencyNotes { id: notes; screen: dock.screen; screenName: dock.screen?.name ?? "" }
    HyprlandFocusGrab {
        active: (Ui.open === "start" || Ui.open === "notes") && Ui.screenName === (dock.screen?.name ?? "")
        windows: [dock, start, notes]
        onCleared: Ui.close()
    }
}
