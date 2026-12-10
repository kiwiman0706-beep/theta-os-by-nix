import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

// タブの中のフォルダ：グリッド（写真はサムネイル）か一覧。押すと開く、フォルダは中へ。上の ← で上のフォルダへ。
// Space ＝中身をのぞく（Sushi。Mac の QuickLook）、矢印で選ぶ、Enter で開く、BackSpace で上へ。
// 動画・PDF などの縮小表示は、Nautilus が作って共有の置き場（~/.cache/thumbnails）に置いたものを使う
// ファイラーからファイルを落とすと、このフォルダに入る
Item {
    id: root
    property var conf: ({})
    property string path: Tabs.expand(conf.path ?? "~")
    property string view: conf.view ?? "grid"
    readonly property var images: ["jpg", "jpeg", "png", "gif", "webp", "bmp", "svg", "avif"]
    readonly property var glyphs: ({ pdf: "󰈦", zip: "󰗄", gz: "󰗄", xz: "󰗄", "7z": "󰗄", mp3: "󰎆", flac: "󰎆", m4a: "󰎆", wav: "󰎆",
        mp4: "󰕧", mkv: "󰕧", mov: "󰕧", webm: "󰕧", md: "󰍔", txt: "󰈙", doc: "󰈬", docx: "󰈬", xls: "󰈛", xlsx: "󰈛", csv: "󰈛",
        ppt: "󰈧", pptx: "󰈧", html: "󰌝", py: "󰌠", js: "󰌞", json: "󰘦", nix: "󱄅", sh: "󰆍", apk: "󰀲" })
    function glyphOf(name, isDir) {
        if (isDir) return "󰉋";
        const ext = name.includes(".") ? name.split(".").pop().toLowerCase() : "";
        return glyphs[ext] ?? "󰈔";
    }
    function isImage(name) { return images.includes((name.split(".").pop() || "").toLowerCase()); }
    readonly property string thumbDir: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/thumbnails/"
    // 縮小表示の置き場の名前は、ファイルの URI の MD5（freedesktop の決まり）
    function uri(fp) { return "file://" + encodeURI(fp).replace(/#/g, "%23").replace(/\?/g, "%3F"); }
    property var have: ({})   // 置き場にある縮小表示（開いたときに一度だけ一覧を読む）
    function cached(fp) { const h = Qt.md5(uri(fp)); return ["large/" + h + ".png", "normal/" + h + ".png"].filter(x => have[x]).map(x => "file://" + thumbDir + x); }
    Process {
        running: true
        command: ["sh", "-c", 'cd "$1" 2>/dev/null && for d in large normal; do ls "$d" 2>/dev/null | sed "s|^|$d/|"; done', "sh", root.thumbDir]
        stdout: StdioCollector { onStreamFinished: { const m = {}; for (const l of text.split("\n")) if (l) m[l] = true; root.have = m; } }
    }
    function preview(fp) {
        Quickshell.execDetached(["dbus-send", "--session", "--type=method_call", "--dest=org.gnome.NautilusPreviewer",
            "/org/gnome/NautilusPreviewer", "org.gnome.NautilusPreviewer.ShowFile", "string:" + uri(fp), "int32:0", "boolean:false"]);
    }
    function open(fp, isDir) {
        if (isDir) root.path = fp;
        else Quickshell.execDetached(["xdg-open", fp]);
    }

    // デスクトップの置き場は、まだ無ければ作る（入れたばかりの PC には無いことがある）
    onConfChanged: if ((conf.path ?? "") === "~/Desktop") Quickshell.execDetached(["mkdir", "-p", Tabs.expand(conf.path)])

    // ファイラーなどからファイルを落とすと、今見ているフォルダへ（移動かコピーかはファイラーの勧めに従う）
    DropArea {
        id: drop
        anchors.fill: parent
        onDropped: d => Tabs.dropInto(root.path, d)
    }
    Rectangle {
        anchors.fill: parent
        visible: drop.containsDrag
        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10)
        border { width: 2; color: Theme.accent }
        z: 10
        Text {
            anchors.centerIn: parent
            text: "󰁅  DROP HERE"
            color: Theme.accent
            font { family: Theme.mono; pixelSize: 14; letterSpacing: 2 }
        }
    }

    FolderListModel {
        id: model
        folder: "file://" + root.path
        showDirsFirst: true
        showHidden: false
        sortField: FolderListModel.Name
    }

    // 見出し：上へ・場所・見せ方の切り替え・ファイラーで開く
    Row {
        id: head
        width: parent.width
        height: 26
        spacing: 8
        component Btn: MouseArea {
            id: b
            property string glyph
            width: 24; height: 24
            hoverEnabled: true
            Text { anchors.centerIn: parent; text: b.glyph; color: b.containsMouse ? Theme.highlight : Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 15 } }
        }
        Btn { glyph: "󰁝"; onClicked: root.path = root.path.replace(/\/[^\/]+\/?$/, "") || "/" }
        Text {
            width: parent.width - 3 * 32
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideLeft
            text: root.path.replace(Quickshell.env("HOME") ?? "", "~")
            color: Theme.muted
            font { family: Theme.mono; pixelSize: 12 }
        }
        Btn { glyph: root.view === "grid" ? "󰕰" : "󰉹"; onClicked: root.view = root.view === "grid" ? "list" : "grid" }
        Btn { glyph: "󰏌"; onClicked: Quickshell.execDetached(["xdg-open", root.path]) }
    }

    Keys.onSpacePressed: { const it = grid.currentItem; if (it) root.preview(it.filePath); }
    Keys.onReturnPressed: { const it = grid.currentItem; if (it) root.open(it.filePath, it.fileIsDir); }
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Backspace) { root.path = root.path.replace(/\/[^\/]+\/?$/, "") || "/"; e.accepted = true; }
    }
    Keys.onLeftPressed: grid.moveCurrentIndexLeft()
    Keys.onRightPressed: grid.moveCurrentIndexRight()
    Keys.onUpPressed: grid.moveCurrentIndexUp()
    Keys.onDownPressed: grid.moveCurrentIndexDown()
    onPathChanged: grid.currentIndex = 0

    GridView {
        id: grid
        anchors { top: head.bottom; topMargin: 6; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        model: model
        readonly property bool asGrid: root.view === "grid"
        cellWidth: asGrid ? width / Math.max(1, Math.floor(width / 104)) : width
        cellHeight: asGrid ? 112 : 30
        boundsBehavior: Flickable.StopAtBounds
        delegate: MouseArea {
            id: cellA
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            width: grid.cellWidth; height: grid.cellHeight
            required property int index
            readonly property bool cur: GridView.isCurrentItem
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            // 触れたものを選ぶ（そのまま Space でのぞける）。中クリックでものぞく
            onContainsMouseChanged: if (containsMouse) { grid.currentIndex = index; root.forceActiveFocus(); }
            onClicked: m => { if (m.button === Qt.MiddleButton) root.preview(filePath); else root.open(filePath, fileIsDir); }
            Rectangle {
                anchors.fill: parent; anchors.margins: 2
                color: cellA.cur ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent"
                border { width: cellA.cur ? 1 : 0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) }
            }

            // グリッド：大きなサムネイルか記号の下に名前
            Item {
                visible: grid.asGrid
                anchors.fill: parent
                // 画像はそのものを、それ以外は Nautilus の作った縮小表示があればそれを（大→普通の順に探す）
                property int tryN: 0
                readonly property var sources: cellA.fileIsDir ? [] : (root.isImage(cellA.fileName) ? ["file://" + cellA.filePath] : []).concat(root.cached(cellA.filePath))
                Image {
                    id: thumb
                    visible: status === Image.Ready
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 6 }
                    width: parent.width - 16; height: 72
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize { width: 192; height: 144 }
                    source: grid.asGrid ? (parent.sources[parent.tryN] ?? "") : ""
                    onStatusChanged: if (status === Image.Error && parent.tryN < parent.sources.length) parent.tryN++
                }
                Text {
                    visible: !thumb.visible
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 12 }
                    text: root.glyphOf(cellA.fileName, cellA.fileIsDir)
                    color: cellA.fileIsDir ? Theme.accent : Theme.accent2
                    font { family: "JetBrainsMono Nerd Font"; pixelSize: 44 }
                }
                Text {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 4 }
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                    text: cellA.fileName
                    color: Theme.fg
                    font { family: Theme.ui; pixelSize: 11 }
                }
            }
            // 一覧：記号と名前
            Row {
                visible: !grid.asGrid
                anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 10
                Text { text: root.glyphOf(cellA.fileName, cellA.fileIsDir); color: cellA.fileIsDir ? Theme.accent : Theme.accent2; font { family: "JetBrainsMono Nerd Font"; pixelSize: 15 } }
                Text { width: grid.width - 50; elide: Text.ElideMiddle; text: cellA.fileName; color: Theme.fg; font { family: Theme.ui; pixelSize: 13 } }
            }
        }
    }
}
