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
            ] }] }
        ]
    })
    property var conf: defaults
    readonly property var left: conf.left ?? []
    readonly property var right: conf.right ?? []

    function find(id) {
        for (const t of left.concat(right)) if (t.id === id) return t;
        return null;
    }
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
