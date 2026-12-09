import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import Quickshell.Services.UPower

// GAZEE：下の灰色の台。黄色い「θ Theta」、立体のボタン、押し込まれた枠の中に時計。
PanelWindow {
    id: bar
    visible: !Ui.barsHidden // Super+B で一時的に隠す（Ui.barsHidden）
    anchors { bottom: true; left: true; right: true }
    implicitHeight: 40
    color: Theme.panel
    WlrLayershell.namespace: "theta-bar"

    readonly property int focusedWs: Hyprland.focusedWorkspace?.id ?? 1
    readonly property var wsIds: {
        const ids = [1, 2, 3, 4];
        for (const w of Hyprland.workspaces.values)
            if (w.id > 0 && !ids.includes(w.id)) ids.push(w.id);
        return ids.sort((a, b) => a - b);
    }
    readonly property var active: ToplevelManager.activeToplevel
    readonly property var entry: active ? DesktopEntries.heuristicLookup(active.appId) : null

    Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 2; color: Theme.highlight }

    component Button3D: MouseArea {
        id: btn
        property bool down: false
        property color face: Theme.panel
        default property alias content: inner.data
        height: 30
        hoverEnabled: true
        Rectangle { anchors.fill: parent; color: btn.face }
        Bevel { sunken: btn.down || btn.pressed }
        Item {
            id: inner
            anchors.fill: parent
            anchors.margins: 2
            anchors.topMargin: btn.down || btn.pressed ? 3 : 2
            anchors.leftMargin: btn.down || btn.pressed ? 3 : 2
        }
    }

    Row {
        anchors { left: parent.left; verticalCenter: parent.verticalCenter; verticalCenterOffset: 1; leftMargin: 6 }
        spacing: 6

        Button3D {
            width: 96
            face: Theme.accent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => Quickshell.execDetached(mouse.button === Qt.RightButton
                ? ["theta-theme", "menu"] : ["rofi", "-show", "drun"])
            Row {
                anchors.centerIn: parent
                spacing: 6
                Text { text: "θ"; color: Theme.onAccent; font { family: "DejaVu Sans"; pixelSize: 16; bold: true } }
                Text { text: "Theta"; color: Theme.onAccent; font { family: Theme.ui; pixelSize: 14; bold: true } }
            }
        }

        Rectangle { width: 2; height: 28; color: Theme.shade; Rectangle { x: 1; width: 1; height: parent.height; color: Theme.highlight } }

        Repeater {
            model: bar.wsIds
            delegate: Button3D {
                required property int modelData
                width: 34
                down: modelData === bar.focusedWs
                face: down ? Theme.raised : Theme.panel
                onClicked: Hyprland.dispatch("workspace " + modelData)
                Text {
                    anchors.centerIn: parent
                    text: modelData
                    color: Theme.fg
                    font { family: Theme.ui; pixelSize: 13; bold: parent.parent.down }
                }
            }
        }

        // 今の窓（アイコンは Gemini で描いたもの）
        Button3D {
            visible: bar.active !== null
            width: Math.min(300, taskRow.implicitWidth + 20)
            down: true
            face: Theme.raised
            Row {
                id: taskRow
                anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 8
                IconImage {
                    implicitSize: 18
                    visible: bar.entry !== null
                    source: bar.entry ? Theme.icon(bar.entry.icon, "application-x-executable") : ""
                }
                Text {
                    width: Math.min(implicitWidth, 250)
                    elide: Text.ElideRight
                    text: bar.active?.title ?? ""
                    color: Theme.fg
                    font { family: Theme.ui; pixelSize: 13; bold: true }
                }
            }
        }
    }

    // 右：押し込まれた枠に、常駐アイコン・音量・電池・時計
    Item {
        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter; verticalCenterOffset: 1 }
        width: well.width + 20; height: 30
        Rectangle { anchors.fill: parent; color: Theme.raised }
        Bevel { sunken: true }
        Row {
            id: well
            anchors.centerIn: parent
            spacing: 12
            Tray { anchors.verticalCenter: parent.verticalCenter; window: bar }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: Audio.volume >= 0
                text: Audio.muted ? "󰝟" : Audio.volume > 60 ? "" : Audio.volume > 20 ? "" : ""
                color: Theme.fg
                font { family: "JetBrainsMono Nerd Font"; pixelSize: 15 }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Quickshell.execDetached(["pwvucontrol"])
                    onWheel: w => Audio.step(w.angleDelta.y > 0 ? 0.05 : -0.05)
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: UPower.displayDevice.isLaptopBattery
                text: Math.round(UPower.displayDevice.percentage * 100) + "%"
                color: Theme.fg
                font { family: Theme.ui; pixelSize: 12 }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(Sys.now, "HH:mm")
                color: Theme.fg
                font { family: Theme.ui; pixelSize: 14; bold: true }
            }
        }
    }
}
