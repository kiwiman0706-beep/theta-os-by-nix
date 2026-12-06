import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland

// ミッションコントロール（Mac と同じ考え方）：今のデスクトップの窓を、重ならないように並べて見せる。
//   開く：Super+Tab ／ トラックパッドを 3 本指で上へ ／ 下のバー左の DESK ／ Mac の F3
//   上の列：デスクトップ（中の窓の縮小図つき）。押す＝そこへ移る、窓をドラッグして落とす＝その窓を移す、＋＝新しいデスクトップ
//   窓：押す＝その窓へ、× か中クリック＝閉じる。キー：←→↑↓ で選ぶ・Enter で開く・1〜9 でデスクトップ・Esc で戻る
// 窓は今の位置から並んだ位置へ動き、閉じるときは元の位置へ戻る（どの窓がどれか見失わないように）。
PanelWindow {
    id: ov
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "theta-overview"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: false

    readonly property bool want: Ui.isOpen("overview", ov.screen)
    property bool shown: false
    onWantChanged: Qt.callLater(sync)
    function sync() {
        if (want) {
            Hyprland.refreshToplevels();
            Hyprland.refreshWorkspaces();
            sel = Math.max(0, wins.findIndex(w => w.activated));
            visible = true;
            shown = false;
            showT.restart();
        } else {
            shown = false;
            hideT.restart();
        }
    }
    Timer { id: showT; interval: 16; onTriggered: { ov.shown = true; keys.forceActiveFocus(); } }
    Timer { id: hideT; interval: 230; onTriggered: if (!ov.want) ov.visible = false }

    readonly property color gold: Theme.accent
    readonly property var mon: Hyprland.monitorFor(ov.screen)
    readonly property var curWs: mon?.activeWorkspace ?? Hyprland.focusedWorkspace
    readonly property real mx: mon?.x ?? 0
    readonly property real my: mon?.y ?? 0
    readonly property real aspect: ov.width > 0 && ov.height > 0 ? ov.width / ov.height : 16 / 10

    // ふつうのデスクトップ（特別なワークスペースは除く）を番号順に
    readonly property var desks: Hyprland.workspaces.values
        .filter(w => w.id > 0 && (!w.monitor || !ov.mon || w.monitor === ov.mon || w.id === ov.curWs?.id))
        .sort((a, b) => a.id - b.id)
    readonly property var wins: (curWs?.toplevels.values ?? []).filter(w => w.wayland)
    property int sel: 0

    function addr(w) { const a = String(w.address ?? ""); return a.startsWith("0x") ? a : "0x" + a; }
    function geo(w) {
        const o = w.lastIpcObject ?? {};
        const at = o.at ?? [ov.mx + ov.width * 0.25, ov.my + ov.height * 0.25];
        const sz = o.size ?? [ov.width * 0.5, ov.height * 0.5];
        return { x: at[0] - ov.mx, y: at[1] - ov.my, w: Math.max(40, sz[0]), h: Math.max(30, sz[1]) };
    }
    function activate(w) {
        Hyprland.dispatch("focuswindow address:" + addr(w));
        Ui.close();
    }
    function closeWin(w) { Hyprland.dispatch("closewindow address:" + addr(w)); refreshT.restart(); }
    function goDesk(id) { Hyprland.dispatch("workspace " + id); Ui.close(); }
    function moveTo(w, id) {
        Hyprland.dispatch("movetoworkspacesilent " + id + ",address:" + addr(w));
        refreshT.restart();
    }
    Timer { id: refreshT; interval: 120; onTriggered: { Hyprland.refreshToplevels(); Hyprland.refreshWorkspaces(); } }

    // ── 地：今の壁紙を暗く敷く（窓の後ろが透けすぎないように）
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.01, 0.03, 0.09, 1)
        opacity: ov.shown ? 0.90 : 0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Image {
            anchors.fill: parent
            source: Theme.t.render ? "file://" + Theme.t.render + "/wallpaper.png" : ""
            fillMode: Image.PreserveAspectCrop
            opacity: 0.35
            asynchronous: true
        }
        MouseArea { anchors.fill: parent; onClicked: Ui.close() }
    }

    // ── キー
    Item {
        id: keys
        focus: true
        Keys.onPressed: ev => {
            const n = ov.wins.length;
            const cols = grid.cols;
            if (ev.key === Qt.Key_Escape) Ui.close();
            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Space) { if (n > 0) ov.activate(ov.wins[ov.sel]); }
            else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Tab) ov.sel = n ? (ov.sel + 1) % n : 0;
            else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Backtab) ov.sel = n ? (ov.sel + n - 1) % n : 0;
            else if (ev.key === Qt.Key_Down) ov.sel = Math.min(n - 1, ov.sel + cols);
            else if (ev.key === Qt.Key_Up) ov.sel = Math.max(0, ov.sel - cols);
            else if (ev.key === Qt.Key_Delete || (ev.key === Qt.Key_W && (ev.modifiers & Qt.ControlModifier))) { if (n > 0) ov.closeWin(ov.wins[ov.sel]); }
            else if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_9) ov.goDesk(ev.key - Qt.Key_0);
            else return;
            ev.accepted = true;
        }
    }

    // ── 上の列：デスクトップ
    readonly property int stripH: Math.round(Math.min(130, ov.height * 0.15))
    Row {
        id: strip
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: ov.shown ? 22 : -ov.stripH - 40 }
        Behavior on anchors.topMargin { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        spacing: 18
        Repeater {
            model: ov.desks
            delegate: Item {
                id: desk
                required property var modelData
                readonly property bool cur: modelData.id === ov.curWs?.id
                readonly property real tw: ov.stripH * ov.aspect
                width: tw; height: ov.stripH + 22
                Rectangle {
                    id: deskBox
                    width: desk.tw; height: ov.stripH
                    color: Qt.rgba(0.04, 0.10, 0.24, 0.92)
                    border.color: drop.containsDrag ? Theme.fg : desk.cur ? ov.gold : Qt.rgba(ov.gold.r, ov.gold.g, ov.gold.b, deskMouse.containsMouse ? 0.8 : 0.35)
                    border.width: desk.cur || drop.containsDrag ? 2 : 1
                    radius: Theme.radius
                    clip: true
                    Image {
                        anchors.fill: parent; anchors.margins: 1
                        source: Theme.t.render ? "file://" + Theme.t.render + "/wallpaper.png" : ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 400
                        asynchronous: true
                        opacity: 0.8
                    }
                    // 中の窓（縮小図）
                    Repeater {
                        model: ov.visible ? desk.modelData.toplevels.values.filter(w => w.wayland) : []
                        delegate: ScreencopyView {
                            required property var modelData
                            readonly property var g: ov.geo(modelData)
                            readonly property real k: deskBox.width / Math.max(1, ov.width)
                            x: g.x * k; y: g.y * k; width: g.w * k; height: g.h * k
                            captureSource: modelData.wayland
                            live: false
                            constraintSize: Qt.size(width * 2, height * 2)
                        }
                    }
                    MouseArea {
                        id: deskMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: ov.goDesk(desk.modelData.id)
                    }
                    DropArea {
                        id: drop
                        anchors.fill: parent
                        onDropped: d => { if (d.source && d.source.win) ov.moveTo(d.source.win, desk.modelData.id); }
                    }
                }
                Text {
                    anchors { horizontalCenter: parent.horizontalCenter; top: deskBox.bottom; topMargin: 5 }
                    text: "DESK " + desk.modelData.id
                    color: desk.cur ? ov.gold : Theme.muted
                    font { family: Theme.display; pixelSize: 13; letterSpacing: 2 }
                }
            }
        }
        // 新しいデスクトップ
        Item {
            width: ov.stripH * 0.5; height: ov.stripH + 22
            Rectangle {
                id: plusBox
                y: ov.stripH * 0.25
                width: parent.width; height: width
                color: plusMouse.containsMouse || plusDrop.containsDrag ? Qt.rgba(ov.gold.r, ov.gold.g, ov.gold.b, 0.18) : Qt.rgba(0.04, 0.10, 0.24, 0.6)
                border.color: Qt.rgba(ov.gold.r, ov.gold.g, ov.gold.b, 0.5)
                border.width: 1
                radius: Theme.radius
                Text { anchors.centerIn: parent; text: "+"; color: ov.gold; font { family: Theme.display; pixelSize: 34 } }
                MouseArea { id: plusMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { Hyprland.dispatch("workspace emptynm"); Ui.close(); } }
                DropArea {
                    id: plusDrop
                    anchors.fill: parent
                    onDropped: d => {
                        if (!d.source || !d.source.win) return;
                        const used = ov.desks.map(w => w.id);
                        let id = 1; while (used.includes(id)) id++;
                        ov.moveTo(d.source.win, id);
                    }
                }
            }
            Text {
                anchors { horizontalCenter: parent.horizontalCenter; top: plusBox.bottom; topMargin: 5 }
                text: "NEW"; color: Theme.muted
                font { family: Theme.display; pixelSize: 13; letterSpacing: 2 }
            }
        }
    }

    // ── 窓を並べる場所
    Item {
        id: grid
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: parent.top
                  topMargin: ov.stripH + 70; leftMargin: 48; rightMargin: 48; bottomMargin: 70 }
        readonly property int n: ov.wins.length
        // 窓の形（横長）に近い区画になるよう、列の数を決める
        readonly property int cols: n <= 1 ? 1 : Math.max(1, Math.min(n, Math.round(Math.sqrt(n * width / Math.max(1, height) / 1.4))))
        readonly property int rows: Math.max(1, Math.ceil(n / cols))
        readonly property real cw: width / cols
        readonly property real ch: height / rows

        Text {
            visible: grid.n === 0 && ov.shown
            anchors.centerIn: parent
            text: "このデスクトップに窓はありません"
            color: Theme.muted
            font { family: Theme.ui; pixelSize: 18 }
        }

        Repeater {
            model: ov.visible ? ov.wins : []
            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property var win: modelData
                readonly property var g: ov.geo(modelData)
                readonly property bool picked: ov.sel === index
                readonly property bool hot: cardMouse.containsMouse || picked
                // 並んだときの区画と、その中での大きさ（窓の縦横の比を保つ）
                readonly property int col: index % grid.cols
                readonly property int row: Math.floor(index / grid.cols)
                readonly property real lastRowShift: row === grid.rows - 1 ? (grid.cols - (grid.n - row * grid.cols)) * grid.cw / 2 : 0
                readonly property real fit: Math.min((grid.cw - 36) / g.w, (grid.ch - 52) / g.h, 1)
                readonly property real gw: g.w * fit
                readonly property real gh: g.h * fit
                readonly property real gx: col * grid.cw + lastRowShift + (grid.cw - gw) / 2
                readonly property real gy: row * grid.ch + (grid.ch - gh - 26) / 2

                x: ov.shown ? gx : g.x - grid.x
                y: ov.shown ? gy : g.y - grid.y
                width: ov.shown ? gw : g.w
                height: ov.shown ? gh : g.h
                z: cardMouse.drag.active ? 10 : 0
                Behavior on x { enabled: !cardMouse.drag.active; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: !cardMouse.drag.active; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                Drag.active: cardMouse.drag.active
                Drag.source: card
                Drag.hotSpot.x: width / 2
                Drag.hotSpot.y: height / 2

                ScreencopyView {
                    id: shot
                    anchors.fill: parent
                    captureSource: card.modelData.wayland
                    live: ov.visible
                    constraintSize: Qt.size(card.gw * 1.5, card.gh * 1.5)
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -3
                    color: "transparent"
                    border.color: card.hot ? ov.gold : Qt.rgba(ov.gold.r, ov.gold.g, ov.gold.b, 0.25)
                    border.width: card.hot ? 2 : 1
                    radius: Theme.radius
                    opacity: ov.shown ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                }
                // アプリのアイコンと題名
                Row {
                    anchors { top: parent.bottom; topMargin: 9; horizontalCenter: parent.horizontalCenter }
                    spacing: 7
                    opacity: ov.shown ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    IconImage {
                        readonly property var e: DesktopEntries.heuristicLookup(card.modelData.wayland?.appId ?? "")
                        implicitSize: 18
                        source: e ? Quickshell.iconPath(e.icon, true) : ""
                        visible: source !== ""
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: card.modelData.title || card.modelData.wayland?.appId || ""
                        width: Math.min(implicitWidth, Math.max(80, card.gw - 30))
                        elide: Text.ElideRight
                        color: card.hot ? Theme.fg : Theme.muted
                        font { family: Theme.ui; pixelSize: 13 }
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                // 押して離す＝開く、動かす＝上のデスクトップへ移す、中クリック＝閉じる
                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    drag.target: card
                    drag.threshold: 12
                    property bool moved: false
                    onEntered: ov.sel = card.index
                    onPressed: moved = false
                    onPositionChanged: if (drag.active) moved = true
                    onReleased: m => {
                        if (m.button === Qt.MiddleButton) { ov.closeWin(card.win); return; }
                        if (!moved) { ov.activate(card.win); return; }
                        card.Drag.drop();
                        card.x = Qt.binding(() => ov.shown ? card.gx : card.g.x - grid.x);
                        card.y = Qt.binding(() => ov.shown ? card.gy : card.g.y - grid.y);
                    }
                }
                // 閉じる
                Rectangle {
                    visible: card.hot && ov.shown
                    anchors { right: parent.right; top: parent.top; margins: -10 }
                    width: 24; height: 24; radius: 12
                    color: xMouse.containsMouse ? ov.gold : Qt.rgba(0.04, 0.10, 0.24, 0.95)
                    border.color: ov.gold; border.width: 1
                    Text { anchors.centerIn: parent; text: "×"; color: xMouse.containsMouse ? Theme.onAccent : ov.gold; font { family: Theme.ui; pixelSize: 15 } }
                    MouseArea { id: xMouse; anchors.fill: parent; hoverEnabled: true; onClicked: ov.closeWin(card.win) }
                }
            }
        }
    }

    // ── 下の案内
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 26 }
        opacity: ov.shown ? 0.8 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        text: "押す：開く　 ドラッグ：上のデスクトップへ移す　 ×・中クリック：閉じる　 1〜9：デスクトップ　 Esc：戻る"
        color: Theme.muted
        font { family: Theme.ui; pixelSize: 12 }
    }
}
