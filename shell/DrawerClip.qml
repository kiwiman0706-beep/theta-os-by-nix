import QtQuick
import Quickshell
import Quickshell.Io

// クリップボードの履歴（cliphist）。上の欄で絞り込み、押すとコピーし直す。
Item {
    id: root
    property var conf: ({})
    property var entries: []
    readonly property var shown: filter.text === "" ? entries : entries.filter(e => e.text.toLowerCase().includes(filter.text.toLowerCase()))

    Process {
        id: list
        command: ["sh", "-c", "cliphist list | head -n 200"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.entries = text.split("\n").filter(l => l !== "").map(l => {
                const i = l.indexOf("\t");
                return { line: l, text: i >= 0 ? l.slice(i + 1) : l };
            })
        }
    }
    function pick(line) {
        Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "sh", line]);
        Ui.close();
    }

    Rectangle {
        id: box
        width: parent.width; height: 30
        color: Qt.rgba(1, 1, 1, 0.05)
        border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4) }
        TextInput {
            id: filter
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.fg
            font { family: Theme.ui; pixelSize: 13 }
            clip: true
            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: filter.text === ""; text: "FILTER"; color: Theme.faint; font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 } }
        }
    }
    ListView {
        anchors { top: box.bottom; topMargin: 6; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        model: root.shown
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        delegate: MouseArea {
            id: row
            required property var modelData
            width: ListView.view.width; height: 34
            hoverEnabled: true
            onClicked: root.pick(modelData.line)
            Rectangle { anchors.fill: parent; color: row.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : Qt.rgba(1, 1, 1, 0.02) }
            Text {
                anchors { left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10; verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                maximumLineCount: 1
                text: row.modelData.text.startsWith("[[ binary") ? "󰋩  " + row.modelData.text : row.modelData.text
                color: Theme.fg
                font { family: Theme.ui; pixelSize: 13 }
            }
        }
    }
}
