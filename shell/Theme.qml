pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// 今のテーマ。theta-theme が ~/.local/state/theta/shell.json に書き、ここが読む。
// 変わるとその場で色が変わり、作り（style）が違えばバーや時計が差し替わる。
Singleton {
    id: root

    readonly property string file: Quickshell.env("THETA_SHELL_JSON")
        || (Quickshell.env("HOME") + "/.local/state/theta/shell.json")

    property var t: ({})
    readonly property var c: t.colors ?? ({})
    readonly property var f: t.fonts ?? ({})

    readonly property string name: t.name ?? "dark"
    // Gemini で描いたアプリのアイコン（theta-theme icons）。名前 → PNG の場所。無ければ今までのアイコンテーマ
    // （Qt は gsettings のアイコンテーマを見ないので、描いた絵はここから直接使う）
    readonly property var appIcons: t.app_icons ?? ({})
    function icon(name, fallback) {
        const p = name ? root.appIcons[name] : undefined;
        return p ? "file://" + p : Quickshell.iconPath(name, fallback);
    }
    readonly property string style: t.style ?? "hud"
    readonly property string label: t.label ?? "DARK"
    readonly property bool dark: (t.mode ?? "dark") === "dark"
    readonly property int radius: t.shape?.radius ?? 0
    // 板（Chamfer）の形：角を切る量の倍率（0 で四角）・二重線・線の太さの上限
    readonly property real cutK: t.shape?.chamfer ?? 1
    readonly property bool doubleLine: t.shape?.double ?? true
    readonly property real lineMax: t.shape?.line ?? 99

    // 色
    property color bg: c.bg ?? "#0A0A0B"
    property color panel: c.panel ?? bg
    property color raised: c.raised ?? panel
    property color fg: c.fg ?? "#EDEDED"
    property color muted: c.muted ?? fg
    property color faint: c.faint ?? muted
    property color line: c.line ?? muted
    property color accent: c.accent ?? "#FF6B1A"
    property color onAccent: c.onAccent ?? bg
    property color accent2: c.accent2 ?? accent
    property color accent3: c.accent3 ?? accent
    property color launch: c.launch ?? accent3
    property color highlight: c.highlight ?? "#FFFFFF"
    property color trim: c.trim ?? accent        // 縁取り（SECURED はバーガンディ）
    property color shade: c.shade ?? "#9A9A9A"
    // 板（メニュー・検索の結果・状態の詳細）の地。テーマに glass があれば、その色の半透明
    readonly property var g: t.glass ?? null
    property color glass: g ? "#" + ("0" + Math.round((g.alpha ?? 0.78) * 255).toString(16)).slice(-2) + String(g.color).slice(1)
                            : Qt.rgba(0.02, 0.06, 0.16, 0.97)


    // 透け具合のつまみ（theta-theme opacity）。上下の帯の不透明度に掛ける（決めていなければ 1）
    readonly property real glassK: t.glass_k ?? 1.0
    function a(alpha) { return Math.min(1, alpha * glassK); }

    readonly property string display: f.display ?? "Oswald"
    readonly property string mono: f.mono ?? "Share Tech Mono"
    readonly property string ui: f.ui ?? "Noto Sans CJK JP"

    function reload() { view.reload(); }
    // 初めの 1 回はその場で読む（blockLoading なので text() は読み終わるまで待つ）
    Component.onCompleted: { try { const x = view.text(); if (x) root.t = JSON.parse(x); } catch (e) {} }

    FileView {
        id: view
        path: root.file
        blockLoading: true      // 初めに読み終えてから部品を出す（読む前の仮の作り（hud）が一瞬映らないように）
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.t = JSON.parse(text());
            } catch (e) {
                console.warn("theta: shell.json を読めません", e);
            }
        }
    }
}
