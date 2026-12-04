import QtQuick
import Quickshell
import Quickshell.Widgets

// 端のタブの中の、ジャンル 1 つ分のアプリ（Genres.qml の仕分けどおり）。押すと起動
Item {
    id: root
    property var conf: ({})
    readonly property string genre: conf.genre ?? ""
    readonly property var apps: { Genres.apps; return Genres.of(genre); }

    GridView {
        id: grid
        anchors.fill: parent
        readonly property int cols: Math.max(1, Math.floor(width / 96))
        cellWidth: width / cols; cellHeight: 92
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.apps
        delegate: MouseArea {
            id: cell
            required property var modelData
            width: grid.cellWidth; height: grid.cellHeight
            hoverEnabled: true
            onClicked: { Ui.close(); modelData.execute(); }
            Rectangle { anchors { fill: parent; margins: 3 } color: cell.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent" }
            IconImage {
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 10 }
                implicitSize: 40
                source: Quickshell.iconPath(cell.modelData.icon, "application-x-executable")
            }
            Text {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 8; leftMargin: 4; rightMargin: 4 }
                horizontalAlignment: Text.AlignHCenter
                text: cell.modelData.name
                color: Theme.muted
                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                font { family: Theme.ui; pixelSize: 11 }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: grid.count === 0
            width: parent.width - 40
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "「" + root.genre + "」のアプリはまだありません。START の「仕分ける」で振り分けてください"
            color: Theme.faint
            font { family: Theme.ui; pixelSize: 12 }
        }
    }
}
