import QtQuick
import Quickshell

// θ の銘板から開くシステムメニュー。電源・セッション・テーマなど、ふだん画面に出しておく必要はないが
// 必ずどこかに要る操作をまとめる。
PopupWindow {
    id: pop
    property var bar
    property Item anchorItem
    anchor.window: bar
    anchor.rect.x: anchorItem ? anchorItem.x : 0
    anchor.rect.y: Ui.band + 6
    visible: Ui.isOpen("menu", bar?.screen)
    implicitWidth: 250
    implicitHeight: col.implicitHeight + 24
    color: "transparent"

    Chamfer { anchors.fill: parent; cut: 12; double: true; fill: Qt.rgba(0.02, 0.06, 0.16, 0.97) }

    Column {
        id: col
        x: 12; y: 12
        width: parent.width - 24
        Repeater {
            model: Ui.actions
            delegate: MouseArea {
                required property var modelData
                required property int index
                width: col.width; height: 34
                hoverEnabled: true
                onClicked: Ui.run(modelData.cmd)
                Rectangle { anchors.fill: parent; color: parent.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent" }
                // 電源まわり（上 4 つ）と、それ以外の間に細線
                Rectangle { visible: index === 4; width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }
                Row {
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 12
                    Text { text: modelData.glyph; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 16 } anchors.verticalCenter: parent.verticalCenter }
                    Text { text: modelData.en; color: Theme.fg; font { family: Theme.mono; pixelSize: 13; letterSpacing: 1 } anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
    }
}
