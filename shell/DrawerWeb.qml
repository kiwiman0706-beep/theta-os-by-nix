import QtQuick
import Quickshell

// Web サービスへの入口。ドロワーには埋め込まず、押すと Chrome のアプリ窓で開く（ログインは Chrome と共有）。
Item {
    id: root
    property var conf: ({})
    function openUrl(u) {
        Ui.close();
        Quickshell.execDetached(["sh", "-c", 'google-chrome-stable --app="$1" 2>/dev/null || chromium --app="$1" 2>/dev/null || xdg-open "$1"', "sh", u]);
    }
    Column {
        width: parent.width
        spacing: 6
        Repeater {
            model: root.conf.links ?? []
            delegate: MouseArea {
                id: l
                required property var modelData
                width: parent.width; height: 40
                hoverEnabled: true
                onClicked: root.openUrl(modelData.url)
                Chamfer { anchors.fill: parent; cut: 8; strokeWidth: 1
                    stroke: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, l.containsMouse ? 0.9 : 0.4)
                    fill: l.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent" }
                Row {
                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    spacing: 12
                    Text { text: l.modelData.icon ?? "󰖟"; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 17 } anchors.verticalCenter: parent.verticalCenter }
                    Text { text: l.modelData.label; color: Theme.fg; font { family: Theme.ui; pixelSize: 14 } anchors.verticalCenter: parent.verticalCenter }
                }
                Text { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }; text: "󰏌"; color: Theme.faint; font { family: "JetBrainsMono Nerd Font"; pixelSize: 13 } }
            }
        }
    }
}
