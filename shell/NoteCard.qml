import QtQuick
import Quickshell
import Quickshell.Widgets

// 通知 1 件（右下に出るものと、ベルの一覧の両方で使う）。押す＝既定の操作をして閉じる、× ＝消す
MouseArea {
    id: card
    required property var note          // Notes.list の 1 件
    property bool popup: false
    signal closeClicked()
    readonly property string pic: {
        const n = note;
        if (n.image) return n.image;
        if (!n.icon) return "";
        if (n.icon.startsWith("/")) return "file://" + n.icon;
        if (n.icon.includes("://")) return n.icon;
        return Quickshell.iconPath(n.icon, true);
    }
    implicitHeight: col.implicitHeight + 20
    hoverEnabled: true
    onClicked: Notes.activate(note.key)

    Chamfer {
        anchors.fill: parent; cut: 9
        fill: card.popup ? Theme.glass : (card.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10) : Qt.rgba(1, 1, 1, 0.03))
        stroke: card.note.urgency === 2 ? "#E0604A" : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, card.popup ? 0.75 : (card.containsMouse ? 0.5 : 0.2))
        strokeWidth: 1
    }
    Item {
        id: icon
        x: 12; y: 12
        width: 34; height: 34
        IconImage { anchors.fill: parent; visible: card.pic !== ""; source: card.pic }
        Text { anchors.centerIn: parent; visible: card.pic === ""; text: "󰂚"; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 22 } }
    }
    Column {
        id: col
        anchors { left: icon.right; leftMargin: 12; right: parent.right; rightMargin: 12; top: parent.top; topMargin: 10 }
        spacing: 3
        Item {
            width: parent.width; height: 14
            Text { width: parent.width - 60; text: card.note.app.toUpperCase(); color: Theme.muted; elide: Text.ElideRight; font { family: Theme.mono; pixelSize: 10; letterSpacing: 2 } }
            Text { anchors.right: parent.right; anchors.rightMargin: 22; text: Notes.ago(card.note.time); color: Theme.faint; font { family: Theme.mono; pixelSize: 10 } }
        }
        Text { width: parent.width; text: card.note.summary; color: Theme.fg; elide: Text.ElideRight; font { family: Theme.ui; pixelSize: 14; weight: Font.DemiBold } }
        Text {
            width: parent.width
            visible: text !== ""
            text: card.note.body
            color: Theme.muted
            wrapMode: Text.Wrap
            maximumLineCount: card.popup ? 3 : 2
            elide: Text.ElideRight
            font { family: Theme.ui; pixelSize: 12 }
        }
        Row {
            visible: card.note.actions.length > 0 && Notes.live[card.note.key] !== undefined
            spacing: 6
            topPadding: 4
            Repeater {
                model: card.note.actions
                delegate: MouseArea {
                    id: ab
                    required property var modelData
                    width: at.implicitWidth + 18; height: 24
                    hoverEnabled: true
                    onClicked: Notes.activate(card.note.key, modelData.id)
                    Rectangle { anchors.fill: parent; color: ab.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2) : "transparent"; border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) } }
                    Text { id: at; anchors.centerIn: parent; text: ab.modelData.text; color: Theme.fg; font { family: Theme.ui; pixelSize: 11 } }
                }
            }
        }
    }
    MouseArea {
        anchors { right: parent.right; top: parent.top; margins: 6 }
        width: 20; height: 20
        visible: card.containsMouse
        onClicked: card.closeClicked()
        Text { anchors.centerIn: parent; text: "󰅖"; color: Theme.muted; font { family: "JetBrainsMono Nerd Font"; pixelSize: 13 } }
    }
}
