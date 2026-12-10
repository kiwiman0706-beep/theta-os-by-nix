import QtQuick
import Quickshell
import Quickshell.Services.UPower

// 右上の状態表示を押すと開く詳細。バーには要点だけを置き、数値や接続先はここで見る。
PopupWindow {
    id: pop
    property var bar
    property Item anchorItem
    anchor.window: bar
    anchor.rect.x: bar ? bar.width - implicitWidth - 8 : 0
    anchor.rect.y: Ui.band + 6
    visible: Ui.isOpen("status", bar?.screen)
    implicitWidth: 380
    implicitHeight: col.implicitHeight + 32
    color: "transparent"

    readonly property color good: "#7FBF8E"

    Chamfer { anchors.fill: parent; cut: 14; double: true; fill: Theme.glass }

    Column {
        id: col
        x: 18; y: 16
        width: parent.width - 36
        spacing: 9

        component Gauge: Row {
            id: g
            property string key
            property real value
            spacing: 10
            Text { width: 90; text: g.key; color: Theme.accent; font { family: Theme.display; pixelSize: 14; letterSpacing: 1 } anchors.verticalCenter: parent.verticalCenter }
            Item {
                width: col.width - 150; height: 6
                anchors.verticalCenter: parent.verticalCenter
                Rectangle { anchors.fill: parent; color: Qt.rgba(1, 1, 1, 0.08) }
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, g.value)); height: parent.height
                    color: g.value > 0.85 ? Theme.launch : Theme.accent2
                    Behavior on width { NumberAnimation { duration: 400 } }
                }
            }
            Text { width: 40; horizontalAlignment: Text.AlignRight; text: Math.round(g.value * 100) + "%"; color: Theme.fg; font { family: Theme.mono; pixelSize: 13 } anchors.verticalCenter: parent.verticalCenter }
        }
        component Line: Row {
            id: ln
            property string key
            property string value
            property color tint: Theme.fg
            spacing: 10
            Text { width: 90; text: ln.key; color: Theme.accent; font { family: Theme.display; pixelSize: 14; letterSpacing: 1 } }
            Text {
                width: col.width - 100
                elide: Text.ElideRight
                text: ln.value
                color: ln.tint
                font { family: Theme.mono; pixelSize: 13 }
            }
        }
        component Button: MouseArea {
            id: b
            property string label
            property var cmd
            width: (col.width - 16) / 3; height: 30
            hoverEnabled: true
            onClicked: if (b.cmd) Ui.run(b.cmd)
            Chamfer { anchors.fill: parent; cut: 6; stroke: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, b.containsMouse ? 0.9 : 0.45); strokeWidth: 1
                fill: b.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent" }
            Text { anchors.centerIn: parent; text: b.label; color: Theme.fg; font { family: Theme.mono; pixelSize: 11; letterSpacing: 1 } }
        }

        Gauge { key: "CPU"; value: Sys.cpu / 100 }
        Gauge { key: "MEMORY"; value: Sys.mem / 100 }
        Gauge { key: "DISK  /"; value: Sys.disk / 100 }
        Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }
        Line {
            key: "NETWORK"
            value: Sys.net !== "" ? "● " + Sys.net : "○ OFFLINE"
            tint: Sys.net !== "" ? pop.good : Theme.launch
        }
        Line {
            key: "TAILNET"
            value: Sys.tailnet !== "" ? "● " + Sys.tailnet : "○ DISCONNECTED"
            tint: Sys.tailnet !== "" ? pop.good : Theme.faint
        }
        Line { key: "DATE"; value: Qt.formatDateTime(Sys.now, "yyyy.MM.dd  dddd") }
        Line { key: "HOST"; value: Sys.host + "  /  " + Sys.user }
        Line { key: "KERNEL"; value: Sys.kernel }
        Line { key: "UPTIME"; value: Sys.uptime }
        Line {
            visible: Audio.volume >= 0
            key: "AUDIO"; value: Audio.muted ? "MUTED" : Audio.volume + "%"
        }
        Line {
            visible: UPower.displayDevice.isLaptopBattery
            key: "POWER"
            value: Math.round(UPower.displayDevice.percentage * 100) + "%" + (UPower.onBattery ? "  ON BATTERY" : "  AC")
        }
        Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }
        Row {
            spacing: 8
            Button { label: "PROCESSES"; cmd: ["kitty", "-e", "btop"] }
            Button { label: "WI-FI"; onClicked: Ui.toggle("wifi", pop.bar?.screen) }
            Button { label: "SOUND"; cmd: ["pwvucontrol"] }
        }
    }
}
