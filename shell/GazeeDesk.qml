import QtQuick
import Quickshell
import Quickshell.Wayland

// GAZEE のデスクトップ：右上に「Clock」の窓（立体の縁・黄色い札・硬い影・針の時計）
PanelWindow {
    id: desk
    anchors { top: true; right: true }
    margins { top: 48; right: 56 }
    implicitWidth: 270
    implicitHeight: 330
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "theta-desk"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    readonly property var days: ["日", "月", "火", "水", "木", "金", "土"]
    readonly property int h: Sys.now.getHours()
    readonly property int m: Sys.now.getMinutes()
    readonly property int s: Sys.now.getSeconds()

    // 硬い影
    Rectangle { x: 10; y: 10; width: win.width; height: win.height; color: "#59000000" }

    Rectangle {
        id: win
        width: 256; height: 316
        color: Theme.panel
        border { width: 2; color: Theme.line }
        Bevel { anchors.margins: 2; w: 2 }

        // 見出しの札
        Rectangle {
            x: 10; y: 10; width: tag.implicitWidth + 24; height: 26
            color: Theme.accent
            Bevel {}
            Rectangle { anchors.fill: parent; color: "transparent"; border { width: 1; color: Theme.line } }
            Text { id: tag; anchors.centerIn: parent; text: "Clock"; color: Theme.onAccent; font { family: Theme.ui; pixelSize: 14; bold: true } }
        }

        // 文字盤
        Item {
            id: face
            x: 18; y: 48; width: 220; height: 220

            Rectangle { x: 6; y: 6; width: 220; height: 220; radius: 110; color: "#33000000" }
            Rectangle {
                anchors.fill: parent; radius: width / 2
                color: "#FFFFFF"
                border { width: 4; color: "#1A1A1A" }
            }
            // ハイライト
            Rectangle { x: 34; y: 18; width: 110; height: 46; radius: 23; color: "#FFFFFF"; opacity: 0.9
                rotation: -20; border { width: 0 } }

            Repeater {
                model: 12
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 30
                    Rectangle {
                        x: parent.width / 2 - width / 2; y: 12
                        width: index % 3 === 0 ? 8 : 4
                        height: index % 3 === 0 ? 20 : 12
                        radius: 2
                        color: index % 3 === 0 ? Theme.accent2 : "#1A1A1A"
                        border { width: index % 3 === 0 ? 2 : 0; color: "#1A1A1A" }
                    }
                }
            }

            component Hand: Rectangle {
                id: hand
                property real angle
                property real len
                x: face.width / 2 - width / 2
                y: face.height / 2 - len
                height: len + 14
                radius: width / 2
                border { width: 2; color: "#1A1A1A" }
                transform: Rotation {
                    origin { x: hand.width / 2; y: hand.len }
                    angle: hand.angle
                    Behavior on angle { RotationAnimation { duration: 250; direction: RotationAnimation.Clockwise; easing.type: Easing.OutBack } }
                }
            }

            Hand { len: 58; width: 12; color: Theme.accent; angle: (desk.h % 12) * 30 + desk.m * 0.5 }
            Hand { len: 84; width: 9; color: Theme.accent2; angle: desk.m * 6 + desk.s * 0.1 }
            Hand { len: 92; width: 4; color: Theme.launch; border.width: 0; angle: desk.s * 6 }
            Rectangle {
                anchors.centerIn: parent; width: 20; height: 20; radius: 10
                color: Theme.accent; border { width: 3; color: "#1A1A1A" }
            }
        }

        // 日付（押し込まれた枠）
        Rectangle {
            x: 18; y: 278; width: 220; height: 28
            color: "#FFFFFF"
            Bevel { sunken: true }
            Text {
                anchors.centerIn: parent
                text: (Sys.now.getMonth() + 1) + "月" + Sys.now.getDate() + "日 (" + desk.days[Sys.now.getDay()] + ")   "
                      + Qt.formatDateTime(Sys.now, "HH:mm")
                color: "#1A1A1A"
                font { family: Theme.ui; pixelSize: 14; bold: true }
            }
        }
    }
}
