import QtQuick
import Quickshell
import Quickshell.Wayland

// SECURED のデスクトップ：左下に「SYSTEM STATUS」の板。中身は実際の値だけ。
PanelWindow {
    id: desk
    anchors { bottom: true; left: true }
    margins { bottom: 28; left: 28 }
    implicitWidth: 430
    implicitHeight: col.implicitHeight + 36
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "theta-desk"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    readonly property var days: ["日", "月", "火", "水", "木", "金", "土"]

    Chamfer {
        anchors.fill: parent; cut: 14; double: true
        fill: Qt.rgba(0.03, 0.08, 0.2, 0.78)
    }

    Column {
        id: col
        x: 20; y: 16
        width: parent.width - 40
        spacing: 10

        Row {
            spacing: 10
            Text { text: "⚠"; color: Theme.accent; font { pixelSize: 20 } anchors.verticalCenter: parent.verticalCenter }
            Text { text: "SYSTEM STATUS"; color: Theme.accent; font { family: Theme.display; pixelSize: 22; letterSpacing: 2 } }
            Text { text: "システム状態"; color: Theme.muted; font { family: Theme.ui; pixelSize: 13 } anchors.verticalCenter: parent.verticalCenter }
        }
        Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) }

        Row {
            spacing: 14
            Text {
                text: Qt.formatDateTime(Sys.now, "HH:mm")
                color: Theme.fg
                font { family: Theme.display; pixelSize: 56; letterSpacing: 2 }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text { text: Qt.formatDateTime(Sys.now, "yyyy.MM.dd") + " (" + desk.days[Sys.now.getDay()] + ")"; color: Theme.muted; font { family: Theme.mono; pixelSize: 15 } }
                Text { text: "UPTIME " + Sys.uptime; color: Theme.faint; font { family: Theme.mono; pixelSize: 13 } }
            }
        }

        component Bar: Row {
            id: b
            property string label
            property string sub
            property real value
            spacing: 10
            Text { text: b.label; width: 92; color: Theme.fg; font { family: Theme.ui; pixelSize: 13 } }
            Item {
                width: 210; height: 10
                anchors.verticalCenter: parent.verticalCenter
                Rectangle { anchors.fill: parent; color: Qt.rgba(1, 1, 1, 0.06); border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35) } }
                Rectangle {
                    x: 2; y: 2; height: parent.height - 4
                    width: (parent.width - 4) * Math.max(0, Math.min(1, b.value))
                    color: b.value > 0.85 ? Theme.launch : Theme.accent2
                    Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                }
            }
            Text { text: b.sub; color: Theme.accent; font { family: Theme.mono; pixelSize: 13 } }
        }

        Bar { label: "CPU 演算"; value: Sys.cpu / 100; sub: Sys.cpu + "%" }
        Bar { label: "MEM 記憶"; value: Sys.mem / 100; sub: Sys.mem + "%" }
        Bar { label: "DISK 保管"; value: Sys.disk / 100; sub: Sys.disk + "%" }

        Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }
        Text {
            text: "HOST " + Sys.host + "   ·   USER " + Sys.user + "   ·   THEME " + Theme.label
            color: Theme.faint
            font { family: Theme.mono; pixelSize: 12 }
        }
    }
}
