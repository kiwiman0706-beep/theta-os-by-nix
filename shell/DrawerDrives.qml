import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

// COMPUTER：Windows の「PC」のように、場所・ドライブ・つないだ機器・ネットワークの共有を並べる。
//   PLACES  … ホーム・ゴミ箱・ネットワーク（Nautilus で開く）と、Nautilus でブックマークしたフォルダ
//   DRIVES  … 内蔵のディスクの区画と USB メモリ・SD・CD（lsblk）。使っている量の棒。押すと開く（まだならマウントしてから）
//             取り外せるものには ⏏（全部の区画を外して電源を切る＝安全に抜ける）
//   DEVICES … スマホ・カメラ（gvfs がつないだ MTP・PTP）
//   NETWORK … NAS などの共有（gvfs の SMB・SFTP、マウントした NFS・CIFS）と、Nautilus に覚えさせたサーバー（smb://…）
// ドロワーを開いている間、4 秒ごとに見直す
Item {
    id: root
    property var conf: ({})
    readonly property string home: Quickshell.env("HOME") ?? ""
    readonly property string gvfsDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000") + "/gvfs"

    // ── 読み込み
    property var drives: []
    property var netMounts: []
    property var marks: []          // Nautilus のブックマーク（GTK の bookmarks）
    Process {
        id: blk
        command: ["lsblk", "-J", "-b", "-o", "PATH,LABEL,SIZE,FSTYPE,MOUNTPOINT,RM,HOTPLUG,TRAN,TYPE,MODEL,FSAVAIL,FSSIZE"]
        stdout: StdioCollector { onStreamFinished: { try { root.drives = root.flatten(JSON.parse(text).blockdevices ?? [], null, []); } catch (e) {} } }
    }
    Process {
        id: net
        command: ["sh", "-c", "findmnt -J -t cifs,smb3,nfs,nfs4,fuse.sshfs,fuse.rclone -o TARGET,SOURCE,FSTYPE || echo '{}'"]
        stdout: StdioCollector { onStreamFinished: { try { root.netMounts = JSON.parse(text).filesystems ?? []; } catch (e) { root.netMounts = []; } } }
    }
    FileView {
        path: root.home + "/.config/gtk-3.0/bookmarks"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.marks = text().split("\n").filter(l => l.trim() !== "").map(l => {
            const i = l.indexOf(" ");
            const uri = i < 0 ? l : l.slice(0, i);
            const name = i < 0 ? decodeURIComponent(uri.replace(/\/$/, "").split("/").pop()) : l.slice(i + 1);
            return { uri: uri, name: name || uri };
        })
    }
    FolderListModel {
        id: gvfs
        folder: "file://" + root.gvfsDir
        showFiles: false
        showDotAndDotDot: false
    }
    function refresh() { blk.running = true; net.running = true; }
    Component.onCompleted: refresh()
    Timer { interval: 4000; running: true; repeat: true; onTriggered: root.refresh() }
    Timer { id: soon; interval: 1500; onTriggered: root.refresh() }

    // lsblk の木を、見せる区画だけの一覧に（swap・LVM の中身・小さな隠し区画・起動用は外す）
    function flatten(devs, disk, out) {
        for (const d of devs) {
            const top = disk ?? d;
            const fs = d.fstype ?? "";
            const mp = d.mountpoint ?? "";
            const small = !mp && (d.size ?? 0) < 600 * 1024 * 1024;
            const skip = (!fs && !mp) || ["swap", "LVM2_member", "crypto_LUKS"].includes(fs) || /zram|loop/.test(d.path)
                || ["/boot", "/boot/efi", "/efi", "[SWAP]"].includes(mp) || small;
            if (!skip) out.push({
                path: d.path, disk: top.path, fs: fs, mp: mp, size: d.size ?? 0,
                avail: d.fsavail ?? 0, total: d.fssize ?? 0,
                label: d.label ?? "",
                model: (top.model ?? "").trim(),
                removable: !!(top.rm || top.hotplug || top.tran === "usb" || top.tran === "mmc") && mp !== "/",
                optical: /\/sr\d/.test(d.path)
            });
            if (d.children) flatten(d.children, top, out);
        }
        return out;
    }
    function hum(b) {
        if (b >= 1e12) return (b / 1e12).toFixed(1) + " TB";
        if (b >= 1e9) return (b / 1e9).toFixed(b >= 1e11 ? 0 : 1) + " GB";
        return Math.round(b / 1e6) + " MB";
    }
    function driveName(d) {
        if (d.mp === "/") return "SYSTEM";
        if (d.label) return d.label;
        if (d.model) return d.model;
        return d.path.replace("/dev/", "");
    }
    // gvfs の名前（smb-share:server=nas.local,share=music など）を読みやすく
    function gvfsInfo(n) {
        if (!n.includes(":")) return { skip: true, device: false, kind: "", name: "", glyph: "" };
        const kind = n.split(":")[0];
        const kv = {};
        for (const p of n.slice(kind.length + 1).split(",")) { const i = p.indexOf("="); if (i > 0) kv[p.slice(0, i)] = decodeURIComponent(p.slice(i + 1).replace(/_/g, " ")); }
        const device = ["mtp", "gphoto2", "afc"].includes(kind);
        const name = kv.share ? kv.share + "  ·  " + (kv.server ?? "") : (kv.host ?? kv.server ?? n);
        return { kind: kind, device: device, name: name, glyph: device ? (kind === "gphoto2" ? "󰄀" : "󰄜") : "󰒍" };
    }

    // ── 操作
    function openPath(p) { Ui.close(); Quickshell.execDetached(["xdg-open", p]); }
    function openUri(u) { Ui.close(); Quickshell.execDetached(["sh", "-c", 'nautilus "$1" 2>/dev/null || xdg-open "$1"', "sh", u]); }
    function openDrive(d) {
        Ui.close();
        Quickshell.execDetached(["sh", "-c",
            'mp=$(findmnt -nro TARGET --source "$1" | head -n1); ' +
            'if [ -z "$mp" ]; then udisksctl mount -b "$1" >/dev/null 2>&1; mp=$(findmnt -nro TARGET --source "$1" | head -n1); fi; ' +
            'if [ -n "$mp" ]; then exec xdg-open "$mp"; else notify-send -a Theta "開けません" "$1 をマウントできませんでした"; fi', "sh", d.path]);
        soon.restart();
    }
    function eject(d) {
        Quickshell.execDetached(["sh", "-c",
            'for p in $(lsblk -nrpo NAME "$1" | tail -n +2); do udisksctl unmount -b "$p" >/dev/null 2>&1; done; ' +
            'if udisksctl power-off -b "$1" >/dev/null 2>&1; then notify-send -a Theta "取り外せます" "$2"; ' +
            'else notify-send -a Theta "取り外せません" "使っているアプリを閉じてから、もう一度"; fi', "sh", d.disk, root.driveName(d)]);
        soon.restart();
    }

    // ── 見た目の部品
    component Head: Item {
        property string text
        width: col.width; height: 28
        Text { anchors { left: parent.left; bottom: parent.bottom; bottomMargin: 5 } text: parent.text; color: Theme.accent; font { family: Theme.mono; pixelSize: 11; letterSpacing: 2 } }
        Rectangle { anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) }
    }
    component Entry: MouseArea {
        id: e
        property string glyph: "󰉋"
        property string title
        property string sub: ""
        property real used: -1           // 0〜1。-1 なら棒を出さない
        property bool canEject: false
        signal ejected()
        width: col.width; height: sub !== "" || used >= 0 ? 52 : 38
        hoverEnabled: true
        Chamfer { anchors.fill: parent; cut: 8; strokeWidth: 1
            stroke: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, e.containsMouse ? 0.9 : 0.35)
            fill: e.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent" }
        Text { id: g; x: 12; anchors.verticalCenter: parent.verticalCenter; text: e.glyph; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 22 } }
        Column {
            x: 46; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 46 - (e.canEject ? 44 : 14)
            spacing: 3
            Text { width: parent.width; elide: Text.ElideRight; text: e.title; color: Theme.fg; font { family: Theme.ui; pixelSize: 14 } }
            Text { visible: e.sub !== ""; width: parent.width; elide: Text.ElideMiddle; text: e.sub; color: Theme.muted; font { family: Theme.mono; pixelSize: 10 } }
            Rectangle {
                visible: e.used >= 0
                width: parent.width; height: 4
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                Rectangle { width: parent.width * Math.max(0, Math.min(1, e.used)); height: parent.height; color: e.used > 0.9 ? Theme.launch : Theme.accent }
            }
        }
        MouseArea {
            visible: e.canEject
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            width: 30; height: 30
            hoverEnabled: true
            onClicked: e.ejected()
            Text { anchors.centerIn: parent; text: "󰕔"; color: parent.containsMouse ? Theme.highlight : Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 18 } }
        }
    }

    Flickable {
        anchors.fill: parent
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: parent.width
            spacing: 5

            Head { text: "PLACES" }
            Entry { glyph: "󰋜"; title: "ホーム"; sub: "~"; onClicked: root.openPath(root.home) }
            Entry { glyph: "󰩹"; title: "ゴミ箱"; onClicked: root.openUri("trash:///") }
            Entry { glyph: "󰛳"; title: "ネットワーク"; sub: "同じ LAN の機器・共有をさがす"; onClicked: root.openUri("network:///") }
            Repeater {
                model: root.marks.filter(m => m.uri.startsWith("file://"))
                delegate: Entry {
                    required property var modelData
                    glyph: "󰉋"; title: modelData.name; sub: decodeURIComponent(modelData.uri.slice(7)).replace(root.home, "~")
                    onClicked: root.openPath(decodeURIComponent(modelData.uri.slice(7)))
                }
            }

            Head { text: "DRIVES" }
            Repeater {
                model: root.drives
                delegate: Entry {
                    required property var modelData
                    glyph: modelData.optical ? "󰗮" : modelData.removable ? "󰕓" : modelData.mp === "/" ? "󰒋" : "󰋊"
                    title: root.driveName(modelData)
                    sub: modelData.mp
                        ? root.hum(modelData.avail) + " 空き / " + root.hum(modelData.total) + "  ·  " + (modelData.fs || "—")
                        : root.hum(modelData.size) + "  ·  " + modelData.fs + "  ·  まだつないでいない（押すとマウント）"
                    used: modelData.mp && modelData.total > 0 ? 1 - modelData.avail / modelData.total : -1
                    canEject: modelData.removable
                    onClicked: root.openDrive(modelData)
                    onEjected: root.eject(modelData)
                }
            }

            Head { text: "DEVICES" }
            Repeater {
                id: devRep
                model: gvfs
                delegate: Entry {
                    required property string fileName
                    required property string filePath
                    readonly property var info: root.gvfsInfo(fileName)
                    visible: info.device && !info.skip
                    height: visible ? 38 : 0
                    glyph: info.glyph; title: info.name
                    onClicked: root.openPath(filePath)
                }
            }

            Head { text: "NETWORK" }
            Repeater {
                model: gvfs
                delegate: Entry {
                    required property string fileName
                    required property string filePath
                    readonly property var info: root.gvfsInfo(fileName)
                    visible: !info.device && !info.skip
                    height: visible ? 52 : 0
                    glyph: info.glyph; title: info.name; sub: info.kind.toUpperCase() + "  ·  つないでいる"
                    onClicked: root.openPath(filePath)
                }
            }
            Repeater {
                model: root.netMounts
                delegate: Entry {
                    required property var modelData
                    glyph: "󰒍"; title: modelData.target.split("/").pop() || modelData.target
                    sub: modelData.source + "  ·  " + modelData.fstype
                    onClicked: root.openPath(modelData.target)
                }
            }
            Repeater {
                model: root.marks.filter(m => !m.uri.startsWith("file://"))
                delegate: Entry {
                    required property var modelData
                    glyph: "󰒍"; title: modelData.name; sub: modelData.uri + "  ·  押すとつなぐ"
                    onClicked: root.openUri(modelData.uri)
                }
            }
            Text {
                width: col.width
                wrapMode: Text.Wrap
                text: "NAS を足すには：ネットワークから開くか、Nautilus の「他の場所」で smb://<NAS の名前>/ につないで、ブックマーク（Ctrl+D）すると、ここに並びます"
                color: Theme.faint
                font { family: Theme.ui; pixelSize: 11 }
            }
        }
    }
}
