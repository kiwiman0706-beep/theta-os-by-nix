import QtQuick
import Quickshell
import Quickshell.Wayland

// 計器盤のデスクトップ時計：大きな時刻、60 の目盛り、日付、CPU・MEM の帯。クリックは下へ通す。
PanelWindow {
    id: desk
    anchors { top: true; left: true }
    margins { top: 70; left: 80 }
    implicitWidth: 640
    implicitHeight: col.implicitHeight + 10
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "theta-desk"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    readonly property int sec: Sys.now.getSeconds()
    readonly property var days: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]

    // 30 個の四角で量を見せる帯
    component Meter: Row {
        id: meter
        property string label
        property int value
        spacing: 10
        Text { text: meter.label; width: 40; color: Theme.faint; font { family: Theme.mono; pixelSize: 13 } }
        Row {
            spacing: 3
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: 30
                delegate: Rectangle {
                    required property int index
                    width: 9; height: 8
                    color: index < Math.round(meter.value * 30 / 100) ? Theme.accent : Theme.raised
                    Behavior on color { ColorAnimation { duration: 300 } }
                }
            }
        }
        Text { text: Sys.pad(meter.value) + "%"; color: Theme.fg; font { family: Theme.mono; pixelSize: 13 } }
    }

    Column {
        id: col
        spacing: 10

        Text {
            text: "SYS.CLOCK  //  LOCAL TIME"
            color: Theme.accent
            font { family: Theme.mono; pixelSize: 14; letterSpacing: 3 }
        }

        Row {
            spacing: 14
            Text {
                id: hm
                text: Qt.formatDateTime(Sys.now, "HH:mm")
                color: Theme.fg
                font { family: Theme.display; pixelSize: 150; weight: Font.Light; letterSpacing: 4 }
            }
            Column {
                anchors.bottom: hm.bottom
                anchors.bottomMargin: 30
                spacing: 2
                Text {
                    text: Sys.pad(desk.sec)
                    color: Theme.accent
                    font { family: Theme.mono; pixelSize: 44 }
                }
                Text {
                    text: "SEC"
                    color: Theme.faint
                    font { family: Theme.mono; pixelSize: 12; letterSpacing: 3 }
                }
            }
        }

        // 秒の目盛り
        Row {
            spacing: 5
            Repeater {
                model: 60
                delegate: Rectangle {
                    required property int index
                    width: 4
                    height: index % 5 === 0 ? 16 : 9
                    anchors.bottom: parent.bottom
                    color: index <= desk.sec ? Theme.accent : Theme.line
                    Behavior on color { ColorAnimation { duration: 160 } }
                }
            }
        }

        Text {
            text: Qt.formatDateTime(Sys.now, "yyyy.MM.dd") + "   " + desk.days[Sys.now.getDay()]
            color: Theme.muted
            font { family: Theme.mono; pixelSize: 22; letterSpacing: 4 }
        }

        Meter { label: "CPU"; value: Sys.cpu }
        Meter { label: "MEM"; value: Sys.mem }
    }
}
