import QtQuick
import Qt.labs.folderlistmodel
import Quickshell

// タブの中のフォルダ：グリッド（写真はサムネイル）か一覧。押すと開く、フォルダは中へ。上の ← で上のフォルダへ。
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
    function open(fp, isDir) {
        if (isDir) root.path = fp;
        else Quickshell.execDetached(["xdg-open", fp]);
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
            hoverEnabled: true
            onClicked: root.open(filePath, fileIsDir)
            Rectangle { anchors.fill: parent; anchors.margins: 2; color: cellA.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent" }

            // グリッド：大きなサムネイルか記号の下に名前
            Item {
                visible: grid.asGrid
                anchors.fill: parent
                Image {
                    id: thumb
                    visible: root.isImage(cellA.fileName) && status === Image.Ready
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 6 }
                    width: parent.width - 16; height: 72
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize { width: 192; height: 144 }
                    source: grid.asGrid && root.isImage(cellA.fileName) ? "file://" + cellA.filePath : ""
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
