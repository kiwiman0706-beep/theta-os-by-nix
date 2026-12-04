import QtQuick
import Quickshell

// 予定・メール（GNOME オンラインアカウントの Google）。データを読む部分は次の段で足す。
// それまでは「つなぐ」ボタン：GNOME の設定の「オンラインアカウント」を開く。
Item {
    id: root
    property var conf: ({})
    readonly property bool isMail: (conf.type ?? "") === "mail"
    Column {
        anchors.centerIn: parent
        width: parent.width - 20
        spacing: 12
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.isMail ? "󰇮" : "󰃭"
            color: Theme.accent
            font { family: "JetBrainsMono Nerd Font"; pixelSize: 34 }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: (root.isMail ? "MAIL" : "CALENDAR") + "  ·  GOOGLE ACCOUNT NOT CONNECTED"
            color: Theme.muted
            font { family: Theme.mono; pixelSize: 12; letterSpacing: 1 }
            wrapMode: Text.WordWrap
        }
        MouseArea {
            id: b
            anchors.horizontalCenter: parent.horizontalCenter
            width: 160; height: 32
            hoverEnabled: true
            onClicked: { Ui.close(); Quickshell.execDetached(["theta-accounts"]); }
            Chamfer { anchors.fill: parent; cut: 7; strokeWidth: 1
                stroke: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, b.containsMouse ? 0.9 : 0.5)
                fill: b.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent" }
            Text { anchors.centerIn: parent; text: "CONNECT"; color: Theme.fg; font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 } }
        }
    }
}
