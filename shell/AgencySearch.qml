import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

// 上のバー中央の出っ張りから下へ伸びる検索（Sherlock・Spotlight のような、打つそばから絞り込む検索）。
// 探すもの：計算・アプリ・開いているウインドウ・システムの操作・ファイル（fd）・最後に Web 検索。
// ↑↓ で選ぶ、Enter で開く、Esc で閉じる。
PanelWindow {
    id: win
    // どの画面のバーから開いたか（screen から求めると表示の切り替えと循環するので、名前で受け取る）
    property string screenName: ""
    readonly property bool shown: Ui.open === "search" && (Ui.screenName === "" || Ui.screenName === screenName)
    visible: shown
    anchors.top: true
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Ui.tabW + Ui.slope * 2 + 4
    implicitHeight: 720
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "theta-search"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None   // 開いたらキーはここへ。ほかの窓を押せばそちらへ移り、閉じる（Exclusive だと移れない）
    // 描いた部分だけがクリックを受け取る（その外は下の窓へ通す）
    mask: Region { item: body }

    readonly property real x0: Ui.slope + 2
    readonly property color gold: Theme.accent
    readonly property string home: Quickshell.env("HOME") ?? ""
    readonly property int rowH: 40

    property string q: ""
    property int sel: 0
    property var files: []
    property string filesFor: ""

    onShownChanged: {
        if (shown) { input.text = ""; files = []; sel = 0; input.forceActiveFocus(); }
    }
    onQChanged: { sel = 0; fileTimer.restart(); }

    // ── 探す
    function score(s, w, ql) {
        s = (s || "").toLowerCase();
        if (!s) return 0;
        if (s.startsWith(ql)) return 3 * w;
        if (s.includes(" " + ql) || s.includes("-" + ql) || s.includes("." + ql)) return 2 * w;
        if (s.includes(ql)) return w;
        return 0;
    }
    function calc(q) {
        const e = q.replace(/^=/, "").replace(/,/g, "").replace(/×/g, "*").replace(/÷/g, "/");
        if (!/^[\d\s+\-*/().%^]+$/.test(e) || !/\d/.test(e)) return null;
        if (!q.startsWith("=") && !/\d\s*[+\-*/%^]\s*[\d(]/.test(e)) return null;
        try {
            const v = Function('"use strict"; return (' + e.replace(/\^/g, "**") + ");")();
            return (typeof v === "number" && isFinite(v)) ? Math.round(v * 1e10) / 1e10 : null;
        } catch (err) { return null; }
    }
    readonly property var results: {
        const q = win.q.trim(), ql = q.toLowerCase();
        if (q === "") return [];
        const out = [];

        const v = calc(q);
        if (v !== null) out.push({ kind: "CALC", glyph: "󰃬", title: "= " + v.toLocaleString(Qt.locale("en_US"), "f", -128), sub: "ENTER TO COPY",
            act: () => Quickshell.execDetached(["wl-copy", String(v)]) });

        const apps = [];
        for (const a of DesktopEntries.applications.values) {
            if (a.noDisplay) continue;
            const s = Math.max(score(a.name, 1, ql), score(a.genericName, 0.6, ql), score((a.keywords || []).join(" "), 0.5, ql), score(a.id, 0.4, ql));
            if (s > 0) apps.push({ s: s, a: a });
        }
        apps.sort((x, y) => y.s - x.s);
        for (const it of apps.slice(0, 5)) {
            const a = it.a;
            out.push({ kind: "APP", icon: a.icon, title: a.name, sub: a.genericName || a.comment || "", act: () => a.execute() });
        }

        let nw = 0;
        for (const t of ToplevelManager.toplevels.values) {
            if (nw >= 3) break;
            if (score(t.title, 1, ql) > 0 || score(t.appId, 1, ql) > 0) {
                const e = DesktopEntries.heuristicLookup(t.appId);
                out.push({ kind: "WINDOW", icon: e ? e.icon : "", glyph: "󰖯", title: t.title, sub: e ? e.name : t.appId, act: () => t.activate() });
                nw++;
            }
        }

        let na = 0;
        for (const a of Ui.actions) {
            if (na >= 2) break;
            if (score(a.en, 1, ql) > 0 || score(a.keys, 0.8, ql) > 0) {
                out.push({ kind: "SYSTEM", glyph: a.glyph, title: a.en, sub: "", act: () => Quickshell.execDetached(a.cmd) });
                na++;
            }
        }

        if (win.filesFor === q) {
            for (const p of win.files) {
                const name = p.replace(/\/$/, "").split("/").pop();
                const dir = p.slice(0, p.length - name.length - (p.endsWith("/") ? 1 : 0)).replace(win.home, "~");
                out.push({ kind: p.endsWith("/") ? "FOLDER" : "FILE", glyph: p.endsWith("/") ? "󰉋" : "󰈔", title: name, sub: dir,
                    act: () => Quickshell.execDetached(["xdg-open", p]) });
            }
        }

        out.push({ kind: "WEB", glyph: "󰖟", title: "Search the web for “" + q + "”", sub: "",
            act: () => Quickshell.execDetached(["xdg-open", "https://www.google.com/search?q=" + encodeURIComponent(q)]) });
        return out;
    }
    function run(i) {
        const r = results[i];
        if (!r) return;
        Ui.close();
        r.act();
    }

    // ファイルは打つ手が止まってから探す（fd：隠しフォルダは除く）
    Timer {
        id: fileTimer
        interval: 220
        onTriggered: {
            const q = win.q.trim();
            if (q.length < 2) { win.files = []; win.filesFor = q; return; }
            finder.query = q;
            finder.command = ["fd", "-i", "-F", "--max-results", "4", "--exclude", "node_modules", "--", q, win.home];
            finder.running = true;
        }
    }
    Process {
        id: finder
        property string query
        stdout: StdioCollector {
            onStreamFinished: {
                if (finder.query !== win.q.trim()) return;
                win.files = text.split("\n").filter(l => l !== "");
                win.filesFor = finder.query;
            }
        }
    }

    // ── 描く
    Item {
        id: body
        x: 0; y: 0
        width: win.width
        height: Ui.tabH + (list.count > 0 ? panel.height : 0)

        // バーの帯と出っ張りを同じ形で重ね、その中に入力欄を置く（バー側の「SEARCH」は開いている間は隠れる）
        Rectangle {
            width: win.width; height: Ui.band
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0.02, 0.05, 0.13, Theme.a(0.96)) }
                GradientStop { position: 1; color: Qt.rgba(0.04, 0.10, 0.24, Theme.a(0.90)) }
            }
        }
        Shape {
            width: win.width; height: Ui.tabH + 2
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: Qt.rgba(0.04, 0.10, 0.24, Theme.a(0.96))
                strokeColor: win.gold
                strokeWidth: 1.5
                startX: 0; startY: Ui.band
                PathLine { x: win.x0 - Ui.slope; y: Ui.band }
                PathLine { x: win.x0; y: Ui.tabH }
                PathLine { x: win.x0 + Ui.tabW; y: Ui.tabH }
                PathLine { x: win.x0 + Ui.tabW + Ui.slope; y: Ui.band }
                PathLine { x: win.width; y: Ui.band }
            }
        }
        Text {
            x: win.x0 + 26; y: 6; height: Ui.tabH - 10
            verticalAlignment: Text.AlignVCenter
            text: "󰍉"
            color: win.gold
            font { family: "JetBrainsMono Nerd Font"; pixelSize: 20 }
        }
        TextInput {
            id: input
            x: win.x0 + 58; y: 6
            width: Ui.tabW - 84; height: Ui.tabH - 10
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.fg
            selectionColor: Qt.rgba(win.gold.r, win.gold.g, win.gold.b, 0.4)
            font { family: Theme.ui; pixelSize: 18 }
            clip: true
            focus: true
            onTextChanged: win.q = text
            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: input.text === ""
                text: "APPS · WINDOWS · FILES · CALC"
                color: Theme.faint
                font { family: Theme.mono; pixelSize: 13; letterSpacing: 2 }
            }
            Keys.onPressed: e => {
                const n = win.results.length;
                if (e.key === Qt.Key_Escape) { Ui.close(); e.accepted = true; }
                else if (e.key === Qt.Key_Down || (e.key === Qt.Key_Tab && n > 0)) { win.sel = (win.sel + 1) % Math.max(1, n); e.accepted = true; }
                else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) { win.sel = (win.sel - 1 + n) % Math.max(1, n); e.accepted = true; }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { win.run(win.sel); e.accepted = true; }
            }
        }

        // 結果（出っ張りの下辺からそのまま下へ伸びる）
        Item {
            id: panel
            x: win.x0; y: Ui.tabH - 1
            width: Ui.tabW
            height: list.count * win.rowH + 16
            clip: true
            Behavior on height { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
            visible: list.count > 0

            Chamfer { anchors.fill: parent; cut: 12; tl: false; tr: false; double: true; fill: Theme.glass }

            Column {
                x: 8; y: 8
                width: parent.width - 16
                Repeater {
                    id: list
                    model: win.results
                    delegate: MouseArea {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool cur: index === win.sel
                        width: parent.width; height: win.rowH
                        hoverEnabled: true
                        onEntered: win.sel = index
                        onClicked: win.run(index)
                        Rectangle {
                            anchors.fill: parent
                            color: row.cur ? Qt.rgba(win.gold.r, win.gold.g, win.gold.b, 0.16) : "transparent"
                            Rectangle { visible: row.cur; width: 2; height: parent.height; color: win.gold }
                        }
                        Item {
                            id: ico
                            x: 12; width: 24; height: 24
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property string path: row.modelData.icon ? Quickshell.iconPath(row.modelData.icon, true) : ""
                            IconImage { anchors.fill: parent; visible: ico.path !== ""; source: ico.path }
                            Text {
                                anchors.centerIn: parent
                                visible: ico.path === ""
                                text: row.modelData.glyph ?? "󰘔"
                                color: win.gold
                                font { family: "JetBrainsMono Nerd Font"; pixelSize: 18 }
                            }
                        }
                        Column {
                            x: 48; width: parent.width - 48 - 80
                            anchors.verticalCenter: parent.verticalCenter
                            Text { width: parent.width; elide: Text.ElideRight; text: row.modelData.title; color: Theme.fg; font { family: Theme.ui; pixelSize: 14 } }
                            Text { width: parent.width; elide: Text.ElideMiddle; visible: text !== ""; text: row.modelData.sub; color: Theme.faint; font { family: Theme.ui; pixelSize: 11 } }
                        }
                        Text {
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            text: row.modelData.kind
                            color: Qt.rgba(win.gold.r, win.gold.g, win.gold.b, row.cur ? 0.9 : 0.5)
                            font { family: Theme.mono; pixelSize: 10; letterSpacing: 2 }
                        }
                    }
                }
            }
        }
    }
}
