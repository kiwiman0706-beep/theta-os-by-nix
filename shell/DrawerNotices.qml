import QtQuick
import Quickshell

// 届いた通知から、条件（rule）に合うものだけを新しい順に（Theta Home Hatch の「通知」の区画と同じ）。
//   rule: { name, apps: [アプリ名の一部…], include: [言葉…], exclude: [言葉…] }
//   例：{ "name": "仕事のチャット", "apps": ["Slack"], "exclude": ["bot"] }
// 押す＝その通知の操作（まだ相手が生きていれば）、× ＝消す。条件は帯の右クリック →「EDIT tabs.json」で
Item {
    id: root
    property var conf: ({})
    readonly property var rule: conf.rule ?? ({})
    readonly property var shown: Notes.list.filter(e => Notes.matches(e, root.rule))

    Item {
        id: head
        width: parent.width; height: 26
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰂚  " + (root.rule.name ?? "NOTICES") + "   " + root.shown.length
            color: Theme.muted
            font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 }
        }
        Text {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: [(root.rule.apps ?? []).join("・"), (root.rule.include ?? []).length ? "＋" + root.rule.include.join("・") : "", (root.rule.exclude ?? []).length ? "－" + root.rule.exclude.join("・") : ""].filter(x => x).join("  ")
            color: Theme.faint
            elide: Text.ElideRight
            width: Math.min(implicitWidth, parent.width / 2)
            font { family: Theme.ui; pixelSize: 10 }
        }
        Rectangle { anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) }
    }
    ListView {
        id: list
        anchors { top: head.bottom; topMargin: 6; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: root.shown
        delegate: NoteCard {
            required property var modelData
            width: list.width
            note: modelData
            onCloseClicked: Notes.remove(modelData.key)
        }
        Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: "NO NOTICES"
            color: Theme.faint
            font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 }
        }
    }
}
