import QtQuick
import Quickshell
import Quickshell.Wayland

// 下のバー右のベルから開く、通知の一覧（新しい順）。押す＝その通知の既定の操作、× ＝消す、CLEAR ＝全部消す。
// QUIET ＝通知を右下に出さない（一覧には残す。緊急のものだけは出す）
PanelWindow {
    id: win
    property string screenName: ""
    readonly property bool shown: Ui.open === "notes" && (Ui.screenName === "" || Ui.screenName === screenName)
    visible: shown || fade.running
    anchors { bottom: true; right: true }
    margins { bottom: 6; right: 10 }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: 420
    implicitHeight: Math.min(680, (screen?.height ?? 900) - 130)
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "theta-notes"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region { item: body }
    onShownChanged: if (shown) { Notes.seen(); Notes.popups = []; body.forceActiveFocus(); }

    component Btn: MouseArea {
        id: b
        property string label
        property bool on: false
        width: t.implicitWidth + 18; height: 24
        hoverEnabled: true
        Rectangle { anchors.fill: parent; color: b.on ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) : b.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent"; border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) } }
        Text { id: t; anchors.centerIn: parent; text: b.label; color: Theme.fg; font { family: Theme.mono; pixelSize: 11; letterSpacing: 1 } }
    }

    Item {
        id: body
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Ui.close()
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { id: fade; duration: 140 } }
        // 開くとき：下（ドック）を軸に、少し奥へ倒れた所から起き上がって出てくる
        property real rise: win.shown ? 1 : 0
        Behavior on rise { NumberAnimation { duration: win.shown ? 260 : 150; easing.type: win.shown ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.1 } }
        transform: [
            Rotation { origin.x: body.width / 2; origin.y: body.height; axis { x: 1; y: 0; z: 0 } angle: (1 - body.rise) * 16 },
            Scale { origin.x: body.width / 2; origin.y: body.height; xScale: 0.94 + 0.06 * body.rise; yScale: 0.94 + 0.06 * body.rise },
            Translate { y: (1 - body.rise) * 24 }
        ]

        Chamfer { anchors.fill: parent; cut: 14; double: true; tl: true; br: true; tr: false; bl: false; fill: Theme.glass }

        Row {
            id: head
            x: 18; y: 16
            spacing: 10
            Text { text: "󰂚"; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 19 } anchors.verticalCenter: parent.verticalCenter }
            Text { text: "NOTIFICATIONS"; color: Theme.accent; font { family: Theme.display; pixelSize: 19; letterSpacing: 2 } anchors.verticalCenter: parent.verticalCenter }
        }
        Row {
            anchors { right: parent.right; rightMargin: 16; verticalCenter: head.verticalCenter }
            spacing: 6
            Btn { label: Notes.quiet ? "󰂛 QUIET" : "QUIET"; on: Notes.quiet; onClicked: Notes.quiet = !Notes.quiet }
            Btn { label: "CLEAR"; visible: Notes.list.length > 0; onClicked: Notes.clear() }
        }
        Rectangle { x: 18; y: 56; width: parent.width - 36; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }

        ListView {
            id: list
            x: 14; y: 66
            width: parent.width - 28; height: parent.height - 80
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: Notes.list
            delegate: NoteCard {
                required property var modelData
                width: list.width
                note: modelData
                onCloseClicked: Notes.remove(modelData.key)
            }
            Text {
                anchors.centerIn: parent
                visible: list.count === 0
                text: "NO NOTIFICATIONS"
                color: Theme.faint
                font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 }
            }
        }
    }
}
