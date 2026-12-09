import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower

// 計器盤（DARK・LIGHT）：上に細いバー。オレンジ 1 色、細い線、等幅の数字。
PanelWindow {
    id: bar
    visible: !Ui.barsHidden // Super+B で一時的に隠す（Ui.barsHidden）
    anchors { top: true; left: true; right: true }
    implicitHeight: 32
    color: Theme.bg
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

    // 下の細い線
    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.line }

    // ── 左：θ・ワークスペース・窓の名前
    Row {
        id: left
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; bottomMargin: 1 }

        MouseArea {
            width: 34; height: parent.height
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => Quickshell.execDetached(mouse.button === Qt.RightButton
                ? ["theta-theme", "menu"] : ["rofi", "-show", "drun"])
            Rectangle { anchors.fill: parent; color: parent.containsMouse ? Qt.lighter(Theme.accent, 1.15) : Theme.accent }
            hoverEnabled: true
            Text {
                anchors.centerIn: parent
                text: "θ"
                color: Theme.onAccent
                font { family: "DejaVu Sans"; pixelSize: 18; bold: true }
            }
        }

        Item {
            id: ws
            width: wsRow.width + 12; height: parent.height
            Row {
                id: wsRow
                x: 6; height: parent.height
                Repeater {
                    model: bar.wsIds
                    delegate: MouseArea {
                        required property int modelData
                        width: 30; height: wsRow.height
                        onClicked: Hyprland.dispatch("workspace " + modelData)
                        Text {
                            anchors.centerIn: parent
                            text: Sys.pad(modelData)
                            color: modelData === bar.focusedWs ? Theme.accent
                                 : bar.occupied.includes(modelData) ? Theme.fg : Theme.faint
                            font { family: Theme.mono; pixelSize: 13 }
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }
                    }
                }
            }
            // 今のワークスペースの下線（すべって動く）
            Rectangle {
                height: 2; width: 22
                y: parent.height - 2
                x: 6 + 4 + 30 * Math.max(0, bar.wsIds.indexOf(bar.focusedWs))
                color: Theme.accent
                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
        }

        Rectangle { width: 1; height: parent.height; color: Theme.line }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 12
            width: Math.min(implicitWidth, bar.width / 2 - 260)
            elide: Text.ElideRight
            text: bar.title.toUpperCase()
            color: Theme.muted
            font { family: Theme.display; pixelSize: 15; letterSpacing: 1 }
        }
    }

    // ── 真ん中：時計と秒の目盛り
    Item {
        anchors.centerIn: parent
        width: clockRow.width; height: parent.height
        Row {
            id: clockRow
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -1
            spacing: 4
            Text {
                text: Qt.formatDateTime(Sys.now, "HH:mm")
                color: Theme.fg
                font { family: Theme.display; pixelSize: 19; letterSpacing: 2 }
            }
            Text {
                anchors.baseline: parent.children[0].baseline
                text: Sys.pad(Sys.now.getSeconds())
                color: Theme.accent
                font { family: Theme.mono; pixelSize: 11 }
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom; anchors.bottomMargin: 1
            x: 0; height: 1
            width: parent.width * Sys.now.getSeconds() / 59
            color: Theme.accent
        }
    }

    // ── 右：計器
    Row {
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom; bottomMargin: 1 }

        component Gauge: Item {
            property string label
            property string value
            property bool alert: false
            width: gRow.width + 22; height: parent.height
            Rectangle { width: 1; height: parent.height; color: Theme.line }
            Row {
                id: gRow
                anchors.centerIn: parent
                spacing: 6
                Text { text: label; color: Theme.faint; font { family: Theme.mono; pixelSize: 11 } anchors.verticalCenter: parent.verticalCenter }
                Text { text: value; color: alert ? Theme.accent : Theme.fg; font { family: Theme.mono; pixelSize: 13 } anchors.verticalCenter: parent.verticalCenter }
            }
        }

        Item {
            width: trayRow.width > 0 ? trayRow.width + 22 : 0; height: parent.height
            Tray { id: trayRow; anchors.centerIn: parent; window: bar }
        }
        Gauge { label: "CPU"; value: Sys.pad(Sys.cpu); alert: Sys.cpu > 85 }
        Gauge { label: "MEM"; value: Sys.pad(Sys.mem); alert: Sys.mem > 85 }
        Gauge {
            label: "VOL"
            value: Audio.volume < 0 ? "--" : Audio.muted ? "MUTE" : Sys.pad(Audio.volume)
            MouseArea {
                anchors.fill: parent
                onClicked: Quickshell.execDetached(["pwvucontrol"])
                onWheel: w => Audio.step(w.angleDelta.y > 0 ? 0.05 : -0.05)
            }
        }
        Gauge {
            visible: UPower.displayDevice.isLaptopBattery
            label: "BAT"
            value: Math.round(UPower.displayDevice.percentage * 100)
            alert: UPower.displayDevice.percentage < 0.2
        }
        MouseArea {
            width: themeText.width + 24; height: parent.height
            onClicked: Quickshell.execDetached(["theta-theme", "menu"])
            Rectangle { width: 1; height: parent.height; color: Theme.line }
            Text {
                id: themeText
                anchors.centerIn: parent
                text: Theme.label
                color: Theme.accent
                font { family: Theme.display; pixelSize: 14; letterSpacing: 2 }
            }
        }
    }
}
