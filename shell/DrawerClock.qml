import QtQuick
import Quickshell

// 時計・タイマー・ストップウォッチ（DeskHatch の道具と同じ役目）。タイマーが終わると通知と音。
Item {
    id: root
    property var conf: ({})
    property int timerLeft: 0          // 残り秒
    property int timerSet: 0
    property bool timerRunning: false
    property real swStart: 0           // ストップウォッチ：動き始めた時刻（ms）
    property real swAcc: 0             // 止めるまでに貯めた ms
    property bool swRunning: false
    property real now: Date.now()

    Timer { interval: 50; running: root.swRunning; repeat: true; onTriggered: root.now = Date.now() }
    Timer {
        interval: 1000; running: root.timerRunning; repeat: true
        onTriggered: {
            root.timerLeft--;
            if (root.timerLeft <= 0) {
                root.timerRunning = false;
                Quickshell.execDetached(["sh", "-c", "notify-send -u critical -a THETA 'TIMER' \"$1 分のタイマーが終わりました\"; canberra-gtk-play -i complete 2>/dev/null || true", "sh", String(Math.round(root.timerSet / 60))]);
            }
        }
    }
    function two(n) { return (n < 10 ? "0" : "") + n; }
    function mmss(s) { return two(Math.floor(s / 60)) + ":" + two(s % 60); }
    readonly property real swMs: swAcc + (swRunning ? now - swStart : 0)

    component Btn: MouseArea {
        id: b
        property string label
        property bool on: false
        width: Math.max(52, t.implicitWidth + 20); height: 30
        hoverEnabled: true
        Chamfer { anchors.fill: parent; cut: 6; strokeWidth: 1
            stroke: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, b.on || b.containsMouse ? 0.9 : 0.45)
            fill: b.on ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : b.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent" }
        Text { id: t; anchors.centerIn: parent; text: b.label; color: Theme.fg; font { family: Theme.mono; pixelSize: 12; letterSpacing: 1 } }
    }
    component Head: Text { color: Theme.accent; font { family: Theme.display; pixelSize: 15; letterSpacing: 2 } }

    Column {
        width: parent.width
        spacing: 12

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(Sys.now, "HH:mm:ss")
            color: Theme.highlight
            font { family: Theme.display; pixelSize: 54; letterSpacing: 2 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(Sys.now, "yyyy.MM.dd  dddd")
            color: Theme.muted
            font { family: Theme.mono; pixelSize: 13; letterSpacing: 1 }
        }
        Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }

        Head { text: "TIMER" }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.mmss(Math.max(0, root.timerLeft))
            color: root.timerRunning ? Theme.highlight : Theme.fg
            font { family: Theme.display; pixelSize: 40; letterSpacing: 2 }
        }
        Flow {
            width: parent.width
            spacing: 6
            Repeater {
                model: [1, 3, 5, 10, 15, 25, 30, 60]
                delegate: Btn {
                    required property int modelData
                    label: modelData + "m"
                    onClicked: { root.timerSet = modelData * 60; root.timerLeft = root.timerSet; root.timerRunning = true; }
                }
            }
        }
        Row {
            spacing: 6
            Btn { label: root.timerRunning ? "PAUSE" : "START"; on: root.timerRunning; onClicked: if (root.timerLeft > 0) root.timerRunning = !root.timerRunning }
            Btn { label: "+1m"; onClicked: { root.timerLeft += 60; root.timerSet += 60; } }
            Btn { label: "RESET"; onClicked: { root.timerRunning = false; root.timerLeft = 0; } }
        }
        Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }

        Head { text: "STOPWATCH" }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.mmss(Math.floor(root.swMs / 1000)) + "." + root.two(Math.floor(root.swMs % 1000 / 10))
            color: root.swRunning ? Theme.highlight : Theme.fg
            font { family: Theme.display; pixelSize: 40; letterSpacing: 2 }
        }
        Row {
            spacing: 6
            Btn {
                label: root.swRunning ? "STOP" : "START"; on: root.swRunning
                onClicked: {
                    if (root.swRunning) { root.swAcc += Date.now() - root.swStart; root.swRunning = false; }
                    else { root.swStart = Date.now(); root.now = root.swStart; root.swRunning = true; }
                }
            }
            Btn { label: "RESET"; onClicked: { root.swRunning = false; root.swAcc = 0; } }
        }
    }
}
