import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

// 人（Google 連絡先。GNOME オンラインアカウントで同期したもの）。Theta Home Hatch の PEOPLE と同じ並び：
// お気に入り（Google のスター、またはここで付けた ☆）を顔で上に、その下に全員。押すとできることが出る：
// メールを書く（Gmail）・Meet・電話番号やアドレスのコピー・Google 連絡先で開く。
// 「貼り付けて登録」：コピーした文章か名刺の画像から Gemini で読み取り、確かめてから Google 連絡先へ保存。
Item {
    id: root
    property var conf: ({})
    property string open: ""                       // 押して広げた人の uid
    property var draft: null                       // 貼り付けて読み取った連絡先（保存前）
    property string note: ""
    readonly property string favFile: (Quickshell.env("HOME") ?? "") + "/.config/theta/people.json"
    property var favs: []                          // ここで付けた ☆（uid）

    readonly property var list: {
        const q = filter.text.trim().toLowerCase();
        return Accounts.people.filter(p => !q || [p.name, p.org].concat(p.emails).concat(p.phones).some(s => (s || "").toLowerCase().includes(q)));
    }
    function fav(p) { return p.starred || favs.includes(p.uid); }
    readonly property var favorites: list.filter(p => fav(p))

    Component.onCompleted: { Accounts.refreshStatus(); Accounts.refreshPeople(); }

    function openUrl(u) { Accounts.open(u); }
    function copy(s) { Quickshell.execDetached(["wl-copy", s]); root.note = "コピーしました：" + s; }
    function toggleFav(uid) {
        const f = favs.includes(uid) ? favs.filter(x => x !== uid) : favs.concat([uid]);
        favs = f;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"', "sh", favFile, JSON.stringify({ favorites: f })]);
    }
    FileView {
        path: root.favFile
        onLoaded: { try { root.favs = JSON.parse(text()).favorites ?? []; } catch (e) {} }
    }

    // 貼り付けて登録
    Process {
        id: extractP
        command: ["theta-accounts", "extract"]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = Accounts.parse(text);
                if (d.error) { root.note = "⚠ " + d.error; return; }
                root.note = "";
                const c = d.contact ?? {};
                root.draft = { name: c.name ?? "", email: (c.emails ?? [])[0] ?? "", phone: (c.phones ?? [])[0] ?? "", org: c.org ?? "", title: c.title ?? "", note: c.note ?? "" };
            }
        }
    }
    Process {
        id: addP
        stdout: StdioCollector {
            onStreamFinished: {
                const d = Accounts.parse(text);
                root.note = d.ok ? "Google 連絡先に保存しました" : "⚠ " + (d.error ?? "保存できませんでした");
                if (d.ok) { root.draft = null; Accounts.refreshPeople(); }
            }
        }
    }
    function save() {
        const d = draft;
        addP.command = ["theta-accounts", "add-contact", JSON.stringify({ name: d.name, emails: d.email ? [d.email] : [], phones: d.phone ? [d.phone] : [],
            org: d.org, title: d.title, note: d.note })];
        addP.running = true;
    }

    component Btn: MouseArea {
        id: b
        property string label
        width: bt.implicitWidth + 16; height: 26
        hoverEnabled: true
        Rectangle { anchors.fill: parent; color: b.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : "transparent"; border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) } }
        Text { id: bt; anchors.centerIn: parent; text: b.label; color: Theme.fg; font { family: Theme.ui; pixelSize: 12 } }
    }
    component Face: Item {
        id: f
        property var person
        property int size: 40
        width: size; height: size
        Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18); border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) } }
        Text { anchors.centerIn: parent; visible: img.status !== Image.Ready; text: (f.person?.name ?? "?").slice(0, 1); color: Theme.accent; font { family: Theme.ui; pixelSize: f.size * 0.42 } }
        ClippingRectangle {
            anchors { fill: parent; margins: 1 }
            radius: width / 2
            color: "transparent"
            Image {
                id: img
                anchors.fill: parent
                source: f.person?.face ?? ""
                fillMode: Image.PreserveAspectCrop
                sourceSize { width: f.size * 2; height: f.size * 2 }
            }
        }
    }

    // ── 上：絞り込みと、貼り付けて登録
    Row {
        id: top
        width: parent.width
        spacing: 8
        Rectangle {
            width: parent.width - pasteBtn.width - 8; height: 30
            color: Qt.rgba(1, 1, 1, 0.05)
            border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, filter.activeFocus ? 0.8 : 0.4) }
            TextInput {
                id: filter
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fg; clip: true
                font { family: Theme.ui; pixelSize: 13 }
                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: filter.text === ""; text: "名前で絞り込み"; color: Theme.faint; font { family: Theme.ui; pixelSize: 12 } }
            }
        }
        Btn { id: pasteBtn; height: 30; label: extractP.running ? "読み取り中…" : "󰆒 貼り付けて登録"; onClicked: if (!extractP.running) { root.note = ""; extractP.running = true; } }
    }
    Text {
        id: noteT
        anchors { top: top.bottom; topMargin: 4 }
        width: parent.width
        visible: root.note !== ""
        height: visible ? implicitHeight : 0
        text: root.note; color: Theme.muted; wrapMode: Text.Wrap
        font { family: Theme.ui; pixelSize: 11 }
    }

    // ── 読み取った連絡先（保存前に確かめる）
    Column {
        id: draftBox
        visible: root.draft !== null
        anchors { top: noteT.bottom; topMargin: 8 }
        width: parent.width
        height: visible ? implicitHeight : 0
        spacing: 6
        Text { text: "読み取った連絡先（直してから保存）"; color: Theme.accent; font { family: Theme.ui; pixelSize: 12 } }
        Repeater {
            model: [["name", "名前"], ["email", "メール"], ["phone", "電話"], ["org", "会社"], ["title", "役職"]]
            delegate: Row {
                required property var modelData
                spacing: 8
                Text { width: 48; anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; color: Theme.faint; font { family: Theme.ui; pixelSize: 11 } }
                Rectangle {
                    width: draftBox.width - 56; height: 26
                    color: Qt.rgba(1, 1, 1, 0.05); border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35) }
                    TextInput {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        color: Theme.fg; font { family: Theme.ui; pixelSize: 12 }
                        text: root.draft ? root.draft[modelData[0]] : ""
                        onTextEdited: { const d = Object.assign({}, root.draft); d[modelData[0]] = text; root.draft = d; }
                    }
                }
            }
        }
        Row {
            spacing: 8
            Btn { label: addP.running ? "保存中…" : "󰆓 Google 連絡先に保存"; onClicked: if (!addP.running && root.draft.name) root.save() }
            Btn { label: "やめる"; onClicked: root.draft = null }
        }
    }

    // ── 一覧（上にお気に入りの顔、その下に全員）
    ListView {
        id: lv
        anchors { top: draftBox.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: root.list
        header: Column {
            width: lv.width
            visible: root.favorites.length > 0
            height: visible ? implicitHeight + 8 : 0
            spacing: 6
            Text { text: "お気に入り"; color: Theme.accent; font { family: Theme.ui; pixelSize: 12 } }
            Flickable {
                width: parent.width; height: 74
                contentWidth: favRow.width; clip: true
                boundsBehavior: Flickable.StopAtBounds
                Row {
                    id: favRow
                    spacing: 10
                    Repeater {
                        model: root.favorites
                        delegate: MouseArea {
                            required property var modelData
                            width: 60; height: 74
                            onClicked: root.open = root.open === modelData.uid ? "" : modelData.uid
                            Face { anchors.horizontalCenter: parent.horizontalCenter; person: parent.modelData; size: 48 }
                            Text { anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: parent.modelData.name; color: Theme.fg; font { family: Theme.ui; pixelSize: 10 } }
                        }
                    }
                }
            }
        }
        delegate: Column {
            id: row
            required property var modelData
            readonly property bool expanded: root.open === modelData.uid
            width: lv.width
            MouseArea {
                id: ma
                width: parent.width; height: 48
                hoverEnabled: true
                onClicked: root.open = row.expanded ? "" : row.modelData.uid
                Rectangle { anchors.fill: parent; color: row.expanded ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : ma.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, 0.02) }
                Face { x: 6; anchors.verticalCenter: parent.verticalCenter; person: row.modelData; size: 36 }
                Column {
                    x: 52; width: parent.width - 80
                    anchors.verticalCenter: parent.verticalCenter
                    Text { width: parent.width; text: row.modelData.name; color: Theme.fg; elide: Text.ElideRight; font { family: Theme.ui; pixelSize: 13 } }
                    Text { width: parent.width; visible: text !== ""; text: [row.modelData.org, row.modelData.title].filter(x => x).join("　"); color: Theme.faint; elide: Text.ElideRight; font { family: Theme.ui; pixelSize: 11 } }
                }
                MouseArea {
                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    width: 22; height: 22
                    onClicked: root.toggleFav(row.modelData.uid)
                    Text { anchors.centerIn: parent; text: root.fav(row.modelData) ? "󰓎" : "󰓒"; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 14 } }
                }
            }
            // 押した人の、できること
            Flow {
                visible: row.expanded
                width: parent.width
                height: visible ? implicitHeight + 10 : 0
                topPadding: 6; leftPadding: 6
                spacing: 6
                Repeater {
                    model: row.modelData.emails
                    delegate: Btn { required property string modelData; label: "󰇮 " + modelData; onClicked: root.openUrl("https://mail.google.com/mail/?view=cm&fs=1&to=" + encodeURIComponent(modelData)) }
                }
                Btn { label: "󰍫 Meet"; onClicked: root.openUrl("https://meet.google.com/new") }
                Repeater {
                    model: row.modelData.phones.concat(row.modelData.emails)
                    delegate: Btn { required property string modelData; label: "󰆏 " + modelData; onClicked: root.copy(modelData) }
                }
                Btn { label: "󰀎 Google 連絡先"; onClicked: root.openUrl("https://contacts.google.com/search/" + encodeURIComponent(row.modelData.emails[0] ?? row.modelData.name)) }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: lv.count === 0 && root.draft === null
            width: parent.width - 40
            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
            text: Accounts.peopleBusy ? "…"
                : Accounts.checked && Accounts.accounts.length === 0 ? "Google アカウントがつながっていません"
                : Accounts.checked && !Accounts.hasContacts ? "アカウントの「連絡先」がオフです。下のボタンで、Google のアカウントの「連絡先」をオンにしてください"
                : Accounts.syncing ? "Google と同期しています…（初めてのときは少しかかります）"
                : "連絡先がありません（同期が終わると出ます。下の SYNC NOW でもう一度）"
            color: Theme.faint; font { family: Theme.ui; pixelSize: 12 }
        }
    }
    Row {
        visible: Accounts.checked && lv.count === 0 && root.draft === null
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: 44 }
        spacing: 8
        Btn { label: Accounts.accounts.length === 0 ? "CONNECT ACCOUNT" : "ACCOUNT SETTINGS"; onClicked: Accounts.setup() }
        Btn { visible: Accounts.hasContacts; label: Accounts.syncing ? "SYNCING…" : "SYNC NOW"; onClicked: Accounts.sync() }
    }
}
