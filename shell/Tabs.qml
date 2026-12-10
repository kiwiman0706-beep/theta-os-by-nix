pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// 左右の端のタブの並びと中身（HomeHatch の「ふつうのタブ」の形）。~/.config/theta/tabs.json、無ければ下の既定。
//   { "left": [タブ…], "right": [タブ…] }
//   タブ：{ id, label, icon（Nerd Font の記号）, width（ドロワーの幅 px）, items: [中身…] }
//   中身：{ type, size: "full" | "half", height（px。省くと残りいっぱい）, …種類ごとの項目 }
//     folder   … path（~ 可）、view: "grid" | "list"
//     calendar … view: "agenda" | "month"、days（agenda の日数）
//     mail     … max（件数）
//     clock    … 時計・タイマー・ストップウォッチ
//     clipboard… クリップボードの履歴（cliphist）
//     web      … links: [{ label, url, icon }]（Chrome のアプリ窓で開く。埋め込まない）
//     apps     … genre（START のジャンル。そのジャンルのアプリを並べる）
//     people   … Google 連絡先（スター付きが先頭）
//     notices  … rule: { name, apps: [アプリ名…], include: [言葉…], exclude: [言葉…] }（届いた通知から、条件に合うもの）
//     drives   … ドライブ・USB・ネットワークの共有（Windows の「PC」のように）
//     bookmarks… Chrome のブックマーク
// フォルダの中身（folder）には、ファイルをドロップして入れられる。デスクトップ（壁紙の上）に落としたものは ~/Desktop に入り、DESKTOP のタブに出る
Singleton {
    id: tabs
    readonly property string file: (Quickshell.env("HOME") ?? "") + "/.config/theta/tabs.json"

    // 版（v）を上げたら、前の tabs.json にも新しい既定のタブを 1 回だけ足す（migrate）
    readonly property int version: 2
    readonly property var defaults: ({
        v: 2,
        left: [
            { id: "desktop", label: "DESKTOP", icon: "󰍹", width: 460, items: [{ type: "folder", path: "~/Desktop", view: "grid" }] },
            { id: "computer", label: "COMPUTER", icon: "󰋊", width: 440, items: [{ type: "drives" }] },
            { id: "files", label: "FILES", icon: "󰉋", width: 460, items: [{ type: "folder", path: "~", view: "grid" }] },
            { id: "downloads", label: "DOWNLOADS", icon: "󰇚", width: 460, items: [{ type: "folder", path: "~/Downloads", view: "list" }] },
            { id: "clip", label: "CLIPBOARD", icon: "󰅌", width: 400, items: [{ type: "clipboard" }] }
        ],
        right: [
            { id: "today", label: "TODAY", icon: "󰃭", width: 440, items: [{ type: "calendar", view: "agenda", days: 3, height: 320 }, { type: "mail", max: 12 }] },
            { id: "calendar", label: "CALENDAR", icon: "󰸗", width: 560, items: [{ type: "calendar", view: "month" }] },
            { id: "timer", label: "TIMER", icon: "󰔛", width: 380, items: [{ type: "clock" }] },
            { id: "web", label: "WEB", icon: "󰖟", width: 380, items: [{ type: "web", links: [
                { label: "Gemini", url: "https://gemini.google.com/app", icon: "󰧑" },
                { label: "Google Maps", url: "https://maps.google.com/", icon: "󰍎" },
                { label: "Google Translate", url: "https://translate.google.com/", icon: "󰗊" },
                { label: "Google Drive", url: "https://drive.google.com/", icon: "󰊶" },
                { label: "Google Keep", url: "https://keep.google.com/", icon: "󰎚" }
            ] }] },
            { id: "bookmarks", label: "BOOKMARKS", icon: "󰃀", width: 440, items: [{ type: "bookmarks" }] },
            { id: "people", label: "PEOPLE", icon: "󰀎", width: 420, items: [{ type: "people" }] }
        ]
    })
    // 版 2 で足したタブ（前の tabs.json に無ければ足す）
    readonly property var added2: [
        { side: "left", at: 0, id: "desktop" }, { side: "left", at: 1, id: "computer" }, { side: "right", at: -1, id: "bookmarks" }
    ]
    function migrate(c) {
        const out = { v: version, left: (c.left ?? defaults.left).slice(), right: (c.right ?? defaults.right).slice() };
        const have = out.left.concat(out.right).map(t => t.id);
        for (const a of added2) {
            if (have.includes(a.id)) continue;
            const t = defaults[a.side].find(x => x.id === a.id);
            const arr = out[a.side];
            if (a.at < 0) arr.push(t); else arr.splice(Math.min(a.at, arr.length), 0, t);
        }
        return out;
    }
    property var conf: defaults
    readonly property var left: conf.left ?? []
    readonly property var right: conf.right ?? []

    function find(id) {
        for (const t of left.concat(right)) if (t.id === id) return t;
        return null;
    }
    // ── 編集（帯の右クリックから）。変えたらすぐ tabs.json に書く
    function save(c) {
        conf = c;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"', "sh", file, JSON.stringify(c, null, 2)]);
    }
    function copy() { return { v: version, left: left.slice(), right: right.slice() }; }
    function sideOf(id) { return left.some(t => t.id === id) ? "left" : right.some(t => t.id === id) ? "right" : ""; }
    function move(id, d) {
        const c = copy(), s = sideOf(id); if (!s) return;
        const a = c[s], i = a.findIndex(t => t.id === id), j = i + d;
        if (j < 0 || j >= a.length) return;
        [a[i], a[j]] = [a[j], a[i]];
        save(c);
    }
    function flip(id) {
        const c = copy(), s = sideOf(id); if (!s) return;
        const o = s === "left" ? "right" : "left";
        const t = c[s].find(x => x.id === id);
        c[s] = c[s].filter(x => x.id !== id);
        c[o] = c[o].concat([t]);
        save(c);
    }
    function remove(id) { const c = copy(); c.left = c.left.filter(t => t.id !== id); c.right = c.right.filter(t => t.id !== id); save(c); }
    function change(id, f) {
        const c = copy(), s = sideOf(id); if (!s) return;
        c[s] = c[s].map(t => t.id === id ? f(Object.assign({}, t)) : t);
        save(c);
    }
    function rename(id, label) { if (label.trim() !== "") change(id, t => { t.label = label.trim(); return t; }); }
    function resize(id, d) { change(id, t => { t.width = Math.max(320, Math.min(900, (t.width ?? 420) + d)); return t; }); }
    function add(side, kind, arg) {
        const tpl = ({
            folder:   { id: "folder", label: (arg || "").split("/").filter(x => x).pop()?.toUpperCase() || "FOLDER", icon: "󰉋", width: 460, items: [{ type: "folder", path: arg || "~", view: "grid" }] },
            today:    defaults.right.find(x => x.id === "today"),
            calendar: defaults.right.find(x => x.id === "calendar"),
            mail:     { id: "mail", label: "MAIL", icon: "󰇮", width: 440, items: [{ type: "mail", max: 20 }] },
            timer:    defaults.right.find(x => x.id === "timer"),
            clipboard: defaults.left.find(x => x.id === "clip"),
            web:      defaults.right.find(x => x.id === "web"),
            desktop:  defaults.left[0],
            computer: defaults.left[1],
            bookmarks: defaults.right.find(x => x.id === "bookmarks"),
            genre:    { id: "genre", label: arg || "APPS", icon: Genres.glyph(arg), width: 420, items: [{ type: "apps", genre: arg }] },
            people:   { id: "people", label: "PEOPLE", icon: "󰀎", width: 420, items: [{ type: "people" }] },
            notices:  { id: "notices", label: "NOTICES", icon: "󰂚", width: 420, items: [{ type: "notices", rule: { name: "ALL" } }] },
        })[kind];
        if (!tpl) return;
        const t = JSON.parse(JSON.stringify(tpl));
        const ids = left.concat(right).map(x => x.id);
        let id = t.id, n = 2;
        while (ids.includes(id)) id = t.id + "-" + n++;
        t.id = id;
        const c = copy();
        c[side] = c[side].concat([t]);
        save(c);
    }
    function reset() { conf = defaults; Quickshell.execDetached(["rm", "-f", file]); }

    // ファイルを落としたとき（DropArea の drop）：dest のフォルダへ。ファイラーが「移動」を勧めたら移動、ほかはコピー。
    // 同じ名前があれば上書きしない（-n）。ファイルでないもの（Web のリンクなど）は .url の小さなファイルにする
    function dropInto(dest, drop) {
        const d = expand(dest);
        const files = [], links = [];
        for (const u of drop.urls ?? []) {
            const s = u.toString();
            if (s.startsWith("file://")) files.push(decodeURIComponent(s.slice(7)));
            else if (/^https?:/.test(s)) links.push(s);
        }
        if (files.length === 0 && links.length === 0 && drop.hasText && /^https?:\/\//.test(drop.text.trim())) links.push(drop.text.trim());
        if (files.length === 0 && links.length === 0) return false;
        const move = drop.proposedAction === Qt.MoveAction;
        drop.accept(move ? Qt.MoveAction : Qt.CopyAction);
        Quickshell.execDetached(["sh", "-c",
            'd=$1; act=$2; shift 2; mkdir -p "$d"; ' +
            'for f; do case "$f" in http*) n=$(printf %s "$f" | sed "s|^[a-z]*://||; s|[/?#].*||"); ' +
            'printf "[InternetShortcut]\\nURL=%s\\n" "$f" > "$d/$n.url";; ' +
            '*) if [ "$act" = move ]; then mv -n -- "$f" "$d"/; else cp -rn -- "$f" "$d"/; fi;; esac; done',
            "sh", d, move ? "move" : "copy"].concat(files, links));
        return true;
    }

    function expand(p) { return (p || "").replace(/^~(?=\/|$)/, Quickshell.env("HOME") ?? ""); }

    FileView {
        path: tabs.file
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const c = JSON.parse(text());
                if ((c.v ?? 1) < tabs.version) tabs.save(tabs.migrate(c));
                else tabs.conf = { v: c.v, left: c.left ?? tabs.defaults.left, right: c.right ?? tabs.defaults.right };
            } catch (e) { console.warn("theta: tabs.json を読めません", e); }
        }
        onLoadFailed: tabs.conf = tabs.defaults
    }
}
