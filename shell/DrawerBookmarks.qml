import QtQuick
import Quickshell
import Quickshell.Io

// BOOKMARKS：Chrome のブックマークを並べる（ブックマークバー・その他・モバイル）。
//   フォルダは押すと中へ、← で戻る。上の欄に打つと、全部の中から探す
//   押すと Chrome（ふつうの窓）で開く。Chrome でブックマークを足すと、ここもすぐ変わる
Item {
    id: root
    property var conf: ({})
    readonly property string home: Quickshell.env("HOME") ?? ""

    property var roots: []          // [{ name, children }]
    property var stack: []          // 今いるフォルダまでの道（いちばん上は roots）
    property string query: ""
    readonly property var here: stack.length ? stack[stack.length - 1].children : roots
    readonly property var shown: query.trim() === "" ? here : search(query.trim().toLowerCase())

    FileView {
        id: chrome
        path: root.home + "/.config/google-chrome/Default/Bookmarks"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.parse(text())
        onLoadFailed: chromium.reload()
    }
    FileView {
        id: chromium
        path: root.home + "/.config/chromium/Default/Bookmarks"
        blockLoading: false
        preload: false
        onLoaded: root.parse(text())
    }
    function parse(t) {
        try {
            const r = JSON.parse(t).roots ?? {};
            const names = { bookmark_bar: "ブックマークバー", other: "その他", synced: "モバイル" };
            const out = [];
            for (const k of ["bookmark_bar", "other", "synced"])
                if (r[k] && (r[k].children ?? []).length) out.push({ type: "folder", name: names[k], children: r[k].children });
            // 中身がバーだけなら、バーの中を最初から見せる
            root.roots = out.length === 1 ? out[0].children : out;
            root.stack = [];
        } catch (e) {}
    }
    function search(q) {
        const out = [];
        const walk = list => { for (const n of list) {
            if (out.length >= 200) return;
            if (n.type === "url") { if ((n.name ?? "").toLowerCase().includes(q) || (n.url ?? "").toLowerCase().includes(q)) out.push(n); }
            else if (n.children) walk(n.children);
        } };
        walk(roots);
        return out;
    }
    function host(u) { const m = /^[a-z]+:\/\/([^/]+)/i.exec(u ?? ""); return m ? m[1].replace(/^www\./, "") : (u ?? ""); }
    function open(u) {
        Ui.close();
        Quickshell.execDetached(["sh", "-c", 'google-chrome-stable "$1" 2>/dev/null || xdg-open "$1"', "sh", u]);
    }

    Column {
        anchors.fill: parent
        spacing: 8

        // 探す欄と ← 戻る
        Row {
            width: parent.width; height: 34; spacing: 6
            MouseArea {
                visible: root.stack.length > 0 && root.query === ""
                width: visible ? 34 : 0; height: 34
                hoverEnabled: true
                onClicked: root.stack = root.stack.slice(0, -1)
                Chamfer { anchors.fill: parent; cut: 6; strokeWidth: 1; stroke: Theme.accent; fill: parent.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15) : "transparent" }
                Text { anchors.centerIn: parent; text: "󰁍"; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 16 } }
            }
            Item {
                width: parent.width - (root.stack.length > 0 && root.query === "" ? 40 : 0); height: 34
                Chamfer { anchors.fill: parent; cut: 6; strokeWidth: 1; stroke: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, find.activeFocus ? 0.9 : 0.4); fill: "transparent" }
                Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: "󰍉"; color: Theme.muted; font { family: "JetBrainsMono Nerd Font"; pixelSize: 14 } }
                TextInput {
                    id: find
                    x: 32; width: parent.width - 42
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.fg
                    font { family: Theme.ui; pixelSize: 13 }
                    clip: true
                    onTextChanged: root.query = text
                    Keys.onEscapePressed: text = ""
                    Keys.onReturnPressed: if (root.shown.length && root.shown[0].type === "url") root.open(root.shown[0].url)
                    Text { visible: !find.text; text: "さがす"; color: Theme.faint; font: find.font }
                }
            }
        }
        // 今の場所
        Text {
            width: parent.width; elide: Text.ElideLeft
            text: root.query !== "" ? "SEARCH  ·  " + root.shown.length
                : "BOOKMARKS" + root.stack.map(s => "  ›  " + s.name).join("")
            color: Theme.accent
            font { family: Theme.mono; pixelSize: 11; letterSpacing: 1.5 }
        }

        ListView {
            width: parent.width
            height: parent.height - 34 - 8 - 16 - 8
            clip: true
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            model: root.shown
            delegate: MouseArea {
                id: row
                required property var modelData
                readonly property bool folder: modelData.type !== "url"
                width: ListView.view.width; height: folder ? 36 : 46
                hoverEnabled: true
                onClicked: folder ? (root.stack = root.stack.concat([modelData])) : root.open(modelData.url)
                Chamfer { anchors.fill: parent; cut: 7; strokeWidth: 1
                    stroke: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, row.containsMouse ? 0.9 : 0.3)
                    fill: row.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent" }
                Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: row.folder ? "󰉋" : "󰖟"; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 17 } }
                Column {
                    x: 38; width: parent.width - 48
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text { width: parent.width; elide: Text.ElideRight; text: row.modelData.name || row.modelData.url || ""; color: Theme.fg; font { family: Theme.ui; pixelSize: 13 } }
                    Text { visible: !row.folder; width: parent.width; elide: Text.ElideRight; text: root.host(row.modelData.url); color: Theme.muted; font { family: Theme.mono; pixelSize: 10 } }
                }
                Text { visible: row.folder; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    text: (row.modelData.children ?? []).length + "  ›"; color: Theme.muted; font { family: Theme.mono; pixelSize: 11 } }
            }
            Text {
                visible: parent.count === 0
                width: parent.width; wrapMode: Text.Wrap
                text: root.query !== "" ? "見つかりません" : "Chrome のブックマークがまだありません（Chrome で ☆ を押すと、ここに並びます）"
                color: Theme.faint; font { family: Theme.ui; pixelSize: 12 }
            }
        }
    }
}
