import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower

// SECURED：紺に金。左に銘板、中央に台形の見出し、右に計器と時計。
PanelWindow {
    id: bar
    anchors { top: true; left: true; right: true }
    implicitHeight: 58
    exclusiveZone: 50
    color: "transparent"
    WlrLayershell.namespace: "theta-bar"

    readonly property int focusedWs: Hyprland.focusedWorkspace?.id ?? 1
    readonly property var wsIds: {
        const ids = [1, 2, 3, 4, 5];
        for (const w of Hyprland.workspaces.values)
            if (w.id > 0 && !ids.includes(w.id)) ids.push(w.id);
        return ids.sort((a, b) => a - b);
    }
    readonly property var occupied: Hyprland.workspaces.values.map(w => w.id)
    readonly property string title: ToplevelManager.activeToplevel?.title ?? ""
    readonly property string headline: Theme.t.bar?.title ?? "THETA SECURED SYSTEM"
    readonly property color gold: Theme.accent
    readonly property color goldDim: Qt.rgba(gold.r, gold.g, gold.b, 0.45)

    // 帯の地（上は濃く、下へ薄く）と金の線
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 46
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.02, 0.05, 0.13, 0.96) }
            GradientStop { position: 1; color: Qt.rgba(0.04, 0.10, 0.24, 0.90) }
        }
    }

    // 中央の台形（見出し）と、その両側に伸びる金の線
    Shape {
        id: tab
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        readonly property real tw: titleText.implicitWidth + 120
        readonly property real x0: (bar.width - tw) / 2
        ShapePath {
            fillColor: Qt.rgba(0.04, 0.10, 0.24, 0.96)
            strokeColor: bar.gold
            strokeWidth: 1.5
            startX: 0; startY: 46
            PathLine { x: tab.x0 - 26; y: 46 }
            PathLine { x: tab.x0; y: 56 }
            PathLine { x: tab.x0 + tab.tw; y: 56 }
            PathLine { x: tab.x0 + tab.tw + 26; y: 46 }
            PathLine { x: bar.width; y: 46 }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: bar.goldDim
            strokeWidth: 1
            startX: tab.x0 - 18; startY: 4
            PathLine { x: tab.x0 + 6; y: 4 }
            PathMove { x: tab.x0 + tab.tw - 6; y: 4 }
            PathLine { x: tab.x0 + tab.tw + 18; y: 4 }
        }
    }
    Text {
        id: titleText
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 8 }
        text: bar.headline
        color: bar.gold
        font { family: Theme.display; pixelSize: 26; letterSpacing: 2 }
        style: Text.Raised
        styleColor: "#000000"
    }

    // ── 左：銘板・ワークスペース・今の窓
    Row {
        anchors { left: parent.left; leftMargin: 8; top: parent.top; topMargin: 5 }
        spacing: 12

        MouseArea {
            width: plateRow.width + 34; height: 36
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            hoverEnabled: true
            onClicked: mouse => Quickshell.execDetached(mouse.button === Qt.RightButton
                ? ["theta-theme", "menu"] : ["rofi", "-show", "drun"])
            Chamfer {
                anchors.fill: parent; cut: 9; double: true
                fill: parent.containsMouse ? Qt.rgba(0.85, 0.7, 0.35, 0.12) : Qt.rgba(0.03, 0.08, 0.2, 0.9)
            }
            Row {
                id: plateRow
                anchors.centerIn: parent
                spacing: 8
                Text { text: "θ"; color: bar.gold; font { family: "DejaVu Sans"; pixelSize: 22; bold: true } anchors.verticalCenter: parent.verticalCenter }
                Text { text: "THETA"; color: bar.gold; font { family: Theme.display; pixelSize: 24; letterSpacing: 2 } anchors.verticalCenter: parent.verticalCenter }
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            Repeater {
                model: bar.wsIds
                delegate: MouseArea {
                    required property int modelData
                    readonly property bool cur: modelData === bar.focusedWs
                    width: 26; height: 24
                    onClicked: Hyprland.dispatch("workspace " + modelData)
                    Chamfer {
                        anchors.fill: parent; cut: 6
                        fill: parent.cur ? bar.gold : "transparent"
                        stroke: parent.cur ? bar.gold : bar.goldDim
                        strokeWidth: 1
                    }
                    Text {
                        anchors.centerIn: parent
                        text: modelData
                        color: parent.cur ? Theme.onAccent : bar.occupied.includes(modelData) ? Theme.fg : Theme.faint
                        font { family: Theme.display; pixelSize: 14 }
                    }
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, Math.min(implicitWidth, bar.width / 2 - titleText.implicitWidth / 2 - 420))
            elide: Text.ElideRight
            text: bar.title
            color: Theme.muted
            font { family: Theme.ui; pixelSize: 13 }
        }
    }

    // ── 右：計器・常駐・時計（銘板の中）
    MouseArea {
        id: rightPlate
        anchors { right: parent.right; rightMargin: 8; top: parent.top; topMargin: 5 }
        width: rightRow.width + 32; height: 36
        Chamfer { anchors.fill: parent; cut: 9; double: true; fill: Qt.rgba(0.03, 0.08, 0.2, 0.9) }

        component Meter: Row {
            id: m
            property string label
            property real value
            spacing: 6
            anchors.verticalCenter: parent.verticalCenter
            Text { text: m.label; color: Theme.fg; font { family: Theme.mono; pixelSize: 12; letterSpacing: 1 } anchors.verticalCenter: parent.verticalCenter }
            Item {
                width: 58; height: 6
                anchors.verticalCenter: parent.verticalCenter
                Rectangle { anchors.fill: parent; color: Qt.rgba(1, 1, 1, 0.08); border { width: 1; color: Qt.rgba(1, 1, 1, 0.12) } }
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, m.value)); height: parent.height
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#1E64B4" }
                        GradientStop { position: 1; color: Theme.accent2 }
                    }
                    Behavior on width { NumberAnimation { duration: 400 } }
                }
            }
        }

        Row {
            id: rightRow
            anchors.centerIn: parent
            spacing: 16
            Meter { label: "CPU"; value: Sys.cpu / 100 }
            Meter { label: "MEM"; value: Sys.mem / 100 }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: Audio.volume >= 0
                text: (Audio.muted ? "󰝟 " : " ") + Audio.volume
                color: Theme.fg
                font { family: "JetBrainsMono Nerd Font"; pixelSize: 13 }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Quickshell.execDetached(["pavucontrol"])
                    onWheel: w => Audio.step(w.angleDelta.y > 0 ? 0.05 : -0.05)
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: UPower.displayDevice.isLaptopBattery
                text: " " + Math.round(UPower.displayDevice.percentage * 100) + "%"
                color: Theme.fg
                font { family: "JetBrainsMono Nerd Font"; pixelSize: 13 }
            }
            Tray { anchors.verticalCenter: parent.verticalCenter; window: bar }
            Rectangle { width: 1; height: 24; color: bar.goldDim; anchors.verticalCenter: parent.verticalCenter }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(Sys.now, "HH:mm:ss")
                color: bar.gold
                font { family: Theme.display; pixelSize: 24; letterSpacing: 1 }
            }
        }
    }
}
