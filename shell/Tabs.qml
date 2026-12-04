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
Singleton {
    id: tabs
    readonly property string file: (Quickshell.env("HOME") ?? "") + "/.config/theta/tabs.json"

    readonly property var defaults: ({
        left: [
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
            { id: "people", label: "PEOPLE", icon: "󰀎", width: 420, items: [{ type: "people" }] }
        ]
    })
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
    function copy() { return { left: left.slice(), right: right.slice() }; }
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
            today:    defaults.right[0],
            calendar: defaults.right[1],
            mail:     { id: "mail", label: "MAIL", icon: "󰇮", width: 440, items: [{ type: "mail", max: 20 }] },
            timer:    defaults.right[2],
            clipboard: defaults.left[2],
            web:      defaults.right[3],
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

    function expand(p) { return (p || "").replace(/^~(?=\/|$)/, Quickshell.env("HOME") ?? ""); }

    FileView {
        path: tabs.file
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const c = JSON.parse(text());
                tabs.conf = { left: c.left ?? tabs.defaults.left, right: c.right ?? tabs.defaults.right };
            } catch (e) { console.warn("theta: tabs.json を読めません", e); }
        }
        onLoadFailed: tabs.conf = tabs.defaults
    }
}
