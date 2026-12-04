import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

// 下のバー左の START：全アプリの一覧（名前順）。打つとその場で絞り込み、Enter で先頭を起動、Esc で閉じる。
// 右クリックでドックにピン留め。ジャンル分け（HomeHatch のカテゴリー）は段階 2 で左に足す。
PanelWindow {
    id: win
    property string screenName: ""
    property var dock: null
    readonly property bool shown: Ui.open === "start" && (Ui.screenName === "" || Ui.screenName === screenName)
    visible: shown || fade.running
    anchors { bottom: true; left: true }
    margins { bottom: 6; left: 10 }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: Ui.narrow ? 560 : 700
    implicitHeight: Math.min(640, (screen?.height ?? 900) - 130)
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "theta-start"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: body }

    property int sel: 0
    onShownChanged: if (shown) { input.text = ""; sel = 0; input.forceActiveFocus(); grid.positionViewAtBeginning(); }

    readonly property var apps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay)
        .slice().sort((a, b) => a.name.localeCompare(b.name, "ja"))
    readonly property var shownApps: {
        const q = input.text.trim().toLowerCase();
        if (q === "") return apps;
        return apps.filter(e => [e.name, e.genericName, e.comment, e.id, (e.keywords || []).join(" ")]
            .some(s => (s || "").toLowerCase().includes(q)));
    }
    function launch(e) { Ui.close(); e.execute(); }

    Item {
        id: body
        anchors.fill: parent
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { id: fade; duration: 140 } }
        transform: Translate { y: win.shown ? 0 : 24; Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } }

        Chamfer {
            anchors.fill: parent; cut: 14; double: true
            tl: false; br: false; tr: true; bl: true
            fill: Theme.glass
        }

        Row {
            id: head
            x: 18; y: 16
            spacing: 12
            Text { text: "󰀻"; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 20 } anchors.verticalCenter: parent.verticalCenter }
            Text { text: "START"; color: Theme.accent; font { family: Theme.display; pixelSize: 20; letterSpacing: 3 } anchors.verticalCenter: parent.verticalCenter }
            Text { text: win.shownApps.length + " APPS"; color: Theme.faint; font { family: Theme.mono; pixelSize: 11; letterSpacing: 2 } anchors.verticalCenter: parent.verticalCenter }
        }
        Rectangle {
            id: box
            anchors { right: parent.right; rightMargin: 18; verticalCenter: head.verticalCenter }
            width: 260; height: 30
            color: Qt.rgba(1, 1, 1, 0.05)
            border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, input.activeFocus ? 0.8 : 0.4) }
            TextInput {
                id: input
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fg
                font { family: Theme.ui; pixelSize: 14 }
                clip: true
                onTextChanged: win.sel = 0
                Keys.onEscapePressed: Ui.close()
                Keys.onReturnPressed: if (win.shownApps[win.sel]) win.launch(win.shownApps[win.sel])
                Keys.onEnterPressed: if (win.shownApps[win.sel]) win.launch(win.shownApps[win.sel])
                Keys.onRightPressed: e => { if (cursorPosition === text.length) win.sel = Math.min(win.sel + 1, win.shownApps.length - 1); else e.accepted = false; }
                Keys.onLeftPressed: e => { if (cursorPosition === text.length && win.sel > 0) win.sel--; else e.accepted = false; }
                Keys.onDownPressed: win.sel = Math.min(win.sel + grid.cols, win.shownApps.length - 1)
                Keys.onUpPressed: win.sel = Math.max(win.sel - grid.cols, 0)
                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: input.text === ""; text: "TYPE TO FILTER"; color: Theme.faint; font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 } }
            }
        }
        Rectangle { x: 18; y: 58; width: parent.width - 36; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }

        GridView {
            id: grid
            readonly property int cols: Math.max(1, Math.floor(width / 108))
            x: 14; y: 66
            width: parent.width - 28; height: parent.height - 80
            cellWidth: width / cols; cellHeight: 96
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.shownApps
            currentIndex: win.sel
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
            delegate: MouseArea {
                id: cell
                required property var modelData
                required property int index
                width: grid.cellWidth; height: grid.cellHeight
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: m => { if (m.button === Qt.RightButton) { if (win.dock) win.dock.togglePin(modelData.id); } else win.launch(modelData); }
                onContainsMouseChanged: if (containsMouse) win.sel = index
                readonly property bool cur: index === win.sel
                Rectangle {
                    anchors { fill: parent; margins: 3 }
                    color: cell.cur ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent"
                    border { width: cell.cur ? 1 : 0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) }
                }
                IconImage {
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 12 }
                    implicitSize: 40
                    source: Quickshell.iconPath(cell.modelData.icon, "application-x-executable")
                }
                Text {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 8; leftMargin: 6; rightMargin: 6 }
                    horizontalAlignment: Text.AlignHCenter
                    text: cell.modelData.name
                    color: cell.cur ? Theme.fg : Theme.muted
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font { family: Theme.ui; pixelSize: 11 }
                }
                // ピン留めの印
                Text {
                    visible: win.dock && win.dock.pins.includes(cell.modelData.id)
                    anchors { right: parent.right; top: parent.top; margins: 8 }
                    text: "󰐃"; color: Theme.accent
                    font { family: "JetBrainsMono Nerd Font"; pixelSize: 11 }
                }
            }
        }
    }
}
