import QtQuick
import Quickshell

// メール：受信トレイの未読（GNOME オンラインアカウントの Google などへ IMAP で読みに行く。既読にはしない）。
// 押すとそのメールを Gmail（ブラウザ）で開く。返信・整理はブラウザに任せる。
Item {
    id: root
    property var conf: ({})
    readonly property int max: conf.max ?? 12

    Component.onCompleted: { Accounts.refreshStatus(); Accounts.refreshMail(max); }

    function ago(t) {
        if (!t) return "";
        const d = new Date(t * 1000), now = Sys.now;
        if (d.toDateString() === now.toDateString()) return Sys.pad(d.getHours()) + ":" + Sys.pad(d.getMinutes());
        return Sys.pad(d.getMonth() + 1) + "/" + Sys.pad(d.getDate());
    }

    component Btn: MouseArea {
        id: b
        property string label
        width: Math.max(28, t.implicitWidth + 16); height: 24
        hoverEnabled: true
        Rectangle { anchors.fill: parent; color: b.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : "transparent"; border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) } }
        Text { id: t; anchors.centerIn: parent; text: b.label; color: Theme.fg; font { family: "JetBrainsMono Nerd Font"; pixelSize: 12 } }
    }

    // 見出し：未読の数と、読み直し
    Item {
        id: head
        width: parent.width; height: 26
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰇮  INBOX" + (Accounts.unread > 0 ? "   " + Accounts.unread + " UNREAD" : "")
            color: Accounts.unread > 0 ? Theme.accent : Theme.muted
            font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 }
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 6
            Text { anchors.verticalCenter: parent.verticalCenter; visible: Accounts.mailBusy; text: "SYNC…"; color: Theme.faint; font { family: Theme.mono; pixelSize: 10; letterSpacing: 1 } }
            Btn { label: "󰑐"; onClicked: Accounts.refreshMail(root.max) }
        }
        Rectangle { anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) }
    }

    ListView {
        id: list
        anchors { top: head.bottom; topMargin: 4; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        spacing: 3
        boundsBehavior: Flickable.StopAtBounds
        model: Accounts.mail
        delegate: Column {
            id: acc
            required property var modelData
            width: list.width
            spacing: 3
            // アカウントが 2 つ以上のときだけ、どのアカウントか出す
            MouseArea {
                visible: Accounts.mail.length > 1 || (acc.modelData.error ?? "") !== ""
                width: parent.width; height: visible ? 22 : 0
                onClicked: if (acc.modelData.inbox) Accounts.open(acc.modelData.inbox)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    elide: Text.ElideRight
                    text: acc.modelData.account + (acc.modelData.error ? "   ⚠ " + acc.modelData.error : "   " + acc.modelData.unread)
                    color: acc.modelData.error ? Qt.rgba(0.9, 0.5, 0.4, 1) : Theme.faint
                    font { family: Theme.mono; pixelSize: 10; letterSpacing: 1 }
                }
            }
            Repeater {
                model: acc.modelData.messages ?? []
                delegate: MouseArea {
                    id: row
                    required property var modelData
                    width: acc.width; height: 44
                    hoverEnabled: true
                    onClicked: Accounts.open(modelData.url || acc.modelData.inbox || "https://mail.google.com/")
                    Rectangle { anchors.fill: parent; color: row.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : Qt.rgba(1, 1, 1, 0.025) }
                    Rectangle { width: 3; height: parent.height - 10; anchors.verticalCenter: parent.verticalCenter; x: 4; color: Theme.accent; opacity: 0.8 }
                    Column {
                        anchors { left: parent.left; leftMargin: 14; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        spacing: 1
                        Item {
                            width: parent.width; height: from.implicitHeight
                            Text { id: from; width: parent.width - when.implicitWidth - 8; text: row.modelData.from; color: Theme.fg; elide: Text.ElideRight; font { family: Theme.ui; pixelSize: 13; weight: Font.DemiBold } }
                            Text { id: when; anchors.right: parent.right; text: root.ago(row.modelData.date); color: Theme.muted; font { family: Theme.mono; pixelSize: 11 } }
                        }
                        Text { width: parent.width; text: row.modelData.subject || "(no subject)"; color: Theme.muted; elide: Text.ElideRight; font { family: Theme.ui; pixelSize: 12 } }
                    }
                }
            }
        }
        // 空・未接続
        Column {
            anchors.centerIn: parent
            visible: list.count === 0 || (Accounts.mail.every(a => (a.messages ?? []).length === 0) && !Accounts.mailBusy)
            spacing: 10
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: !Accounts.checked || Accounts.mailBusy && Accounts.mail.length === 0 ? "…"
                    : !Accounts.hasMail ? "NO MAIL ACCOUNT"
                    : Accounts.mailError !== "" ? "⚠ " + Accounts.mailError : "NO UNREAD MAIL"
                color: Theme.faint
                font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 }
            }
            Btn {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: Accounts.checked && !Accounts.hasMail
                label: "CONNECT ACCOUNT"
                onClicked: Accounts.setup()
            }
        }
    }
}
