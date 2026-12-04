pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// アプリのジャンル分け（Theta Home Hatch の Categories と同じ考え方。自分で仕分ける）。
// ~/.config/theta/genres.json：{ "genres": [並び], "apps": { デスクトップ ID: ジャンル } }
// 仕分けていないアプリには、アプリの申告（.desktop の Categories）から「おすすめ」を出すだけで、勝手には入れない。
Singleton {
    id: root
    readonly property string file: (Quickshell.env("HOME") ?? "") + "/.config/theta/genres.json"

    readonly property var presets: ["仕事", "連絡", "写真・カメラ", "音楽・動画", "ニュース・読む", "地図・移動", "お金・買い物",
        "ツール", "Hatch", "ゲーム", "設定・端末", "開発", "AI", "Office・文書"]
    readonly property var glyphs: ({ "仕事": "󰃖", "連絡": "󰭹", "写真・カメラ": "󰄀", "音楽・動画": "󰝚", "ニュース・読む": "󰎕",
        "地図・移動": "󰍎", "お金・買い物": "󰄐", "ツール": "󰖷", "Hatch": "󰛨", "ゲーム": "󰊴", "設定・端末": "󰒓",
        "開発": "󰅩", "AI": "󰚩", "Office・文書": "󰈙" })
    function glyph(g) { return glyphs[g] ?? "󰉋"; }

    property var genres: presets
    property var apps: ({})

    // 見せるアプリ（隠すものを除き、名前順）
    readonly property var all: DesktopEntries.applications.values
        .filter(e => !e.noDisplay)
        .slice().sort((a, b) => a.name.localeCompare(b.name, "ja"))
    readonly property var unsorted: all.filter(e => !apps[e.id])
    function of(g) { return all.filter(e => apps[e.id] === g); }
    function count(g) { let n = 0; for (const k in apps) if (apps[k] === g) n++; return n; }

    function set(id, g) {
        const a = Object.assign({}, apps);
        if (g) a[id] = g; else delete a[id];
        apps = a;
        save();
    }
    function save() {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"', "sh", file,
            JSON.stringify({ genres: genres, apps: apps }, null, 2)]);
    }

    // おすすめ（分からなければ ""）
    function suggest(e) {
        const id = (e.id || "").toLowerCase(), name = (e.name || "").toLowerCase();
        const cats = (e.categories || []).map(c => c.toLowerCase());
        const has = (...xs) => xs.some(x => cats.includes(x));
        if (id.startsWith("app.thetahatch") || name.includes("hatch")) return "Hatch";
        if (/claude|chatgpt|gemini|copilot|codex|ollama|perplexity/.test(name)) return "AI";
        if (/mail|thunderbird|evolution|slack|discord|telegram|signal|zoom|teams|meet|contacts/.test(id + " " + name) || has("chat", "email", "instantmessaging", "telephony")) return "連絡";
        if (has("game") || /steam|lutris|heroic/.test(id)) return "ゲーム";
        if (has("development", "ide", "debugger", "revisioncontrol") || /code|kitty|foot|terminal|yazi/.test(id)) return "開発";
        if (has("office", "wordprocessor", "spreadsheet", "presentation") || /pdf|papers|libreoffice|craft/.test(id + " " + name)) return "Office・文書";
        if (has("photography", "graphics", "2dgraphics", "rastergraphics", "scanning") || /loupe|camera|snapshot|gimp|krita|satty/.test(id)) return "写真・カメラ";
        if (has("audio", "video", "audiovideo", "music", "player")) return "音楽・動画";
        if (has("maps") || /map|navi/.test(id)) return "地図・移動";
        if (has("finance")) return "お金・買い物";
        if (has("news", "feed", "viewer") && has("network")) return "ニュース・読む";
        if (has("settings", "system", "monitor", "packagemanager", "hardwaresettings") || /control|settings|pwvu|nm-connection|seahorse|btop|online-accounts|waydroid/.test(id)) return "設定・端末";
        if (has("webbrowser")) return "仕事";
        if (has("utility", "accessories", "filemanager", "archiving", "texteditor", "calculator")) return "ツール";
        return "";
    }

    FileView {
        path: root.file
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const c = JSON.parse(text());
                if (Array.isArray(c.genres) && c.genres.length) root.genres = c.genres;
                root.apps = c.apps ?? {};
            } catch (e) { console.warn("theta: genres.json を読めません", e); }
        }
    }
}
