pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// 声でアプリを起動（Theta Home Hatch の VoiceMatch と同じ決め方）。
// 聞き取りは theta-voice listen（Vosk。オフライン）、呼び方は readings.json（theta-voice readings が Gemini で作る）。
// START の長押し・Super+M で始める。はっきり 1 つに決まったときだけ起動し、決まらなければ候補を START に出す。
Singleton {
    id: root
    readonly property string file: (Quickshell.env("XDG_STATE_HOME") || ((Quickshell.env("HOME") ?? "") + "/.local/state")) + "/theta/readings.json"
    property var readings: ({})
    property string state: ""        // "" | "download" | "listening" | "done" | "fail"
    property string status: ""
    property var candidates: []      // 決まらなかったときの候補（DesktopEntry）

    function start() {
        if (listen.running) { listen.signal(15); return; }
        candidates = [];
        state = "listening"; status = "LISTENING…";
        listen.running = true;
        if (Object.keys(readings).length === 0 && !prep.running) prep.running = true;   // 呼び方がまだなら作っておく
    }
    function prepare() { if (!prep.running) prep.running = true; }

    // ── 言葉をそろえる（NFKC・小文字・空白と記号を消す・ひらがなをカタカナに）
    readonly property var suffixes: ["を開いて", "開いて", "をひらいて", "ひらいて", "を起動して", "を起動", "起動して", "起動", "を開く", "開く", "アプリ", "お願い", "して", "をきどうして", "をきどう", "きどう"]
    function normalize(s) {
        let out = "";
        for (const ch of (s || "").normalize("NFKC").toLowerCase()) {
            if (/[\s・･\-_.,、。!?！？「」()（）]/.test(ch)) continue;
            const c = ch.charCodeAt(0);
            out += (c >= 0x3041 && c <= 0x3096) ? String.fromCharCode(c + 0x60) : ch;
        }
        return out;
    }
    function core(spoken) {
        let s = normalize(spoken), changed = true;
        const sx = suffixes.map(normalize);
        while (changed) {
            changed = false;
            for (const x of sx) if (s.length > x.length && s.endsWith(x)) { s = s.slice(0, -x.length); changed = true; }
        }
        return s;
    }
    function lcs(a, b) {
        const dp = new Array(b.length + 1).fill(0);
        for (let i = 1; i <= a.length; i++) {
            let prev = 0;
            for (let j = 1; j <= b.length; j++) {
                const tmp = dp[j];
                dp[j] = a[i - 1] === b[j - 1] ? prev + 1 : Math.max(dp[j], dp[j - 1]);
                prev = tmp;
            }
        }
        return dp[b.length];
    }
    // 0〜100：同じ 100、前が同じ 80、含む 60、あとは似ている度合い
    function score(label, spoken) {
        const a = normalize(label), b = core(spoken);
        if (!a || !b) return 0;
        if (a === b) return 100;
        if (b.length >= 2 && (a.startsWith(b) || b.startsWith(a))) return 80;
        if (b.length >= 2 && (a.includes(b) || b.includes(a))) return 60;
        return Math.floor(lcs(a, b) * 50 / Math.max(a.length, b.length));
    }
    function names(e) { return [e.name].concat(readings[e.id] ?? []); }
    function pick(heard) {
        const apps = Genres.all;
        let best = [];
        for (const h of heard) {
            if (!h) continue;
            const scored = apps.map(e => ({ e: e, s: Math.max(...names(e).map(n => score(n, h))) })).sort((x, y) => y.s - x.s);
            if (scored.length && scored[0].s >= 80 && scored[0].s > (scored[1]?.s ?? 0)) return { app: scored[0].e, top: [] };
            if (!best.length || scored[0].s > best[0].s) best = scored;
        }
        return { app: null, top: best.filter(x => x.s >= 40).slice(0, 6).map(x => x.e) };
    }

    Process {
        id: listen
        command: ["theta-voice", "listen"]
        stdout: SplitParser {
            onRead: line => {
                let d;
                try { d = JSON.parse(line); } catch (e) { return; }
                if (d.error) { root.state = "fail"; root.status = "⚠ " + d.error; return; }
                if (d.state === "download") { root.state = "download"; root.status = "音声モデルを準備中 " + d.pct + "%"; return; }
                if (d.state === "listening") { root.state = "listening"; root.status = "LISTENING…"; return; }
                if (d.partial !== undefined) { root.status = d.partial; return; }
                if (d.text !== undefined) {
                    if (!d.text) { root.state = "fail"; root.status = "聞き取れませんでした"; return; }
                    const r = root.pick([d.text, d.kana]);
                    if (r.app) {
                        root.state = "done"; root.status = "「" + d.text + "」→ " + r.app.name;
                        r.app.execute();
                        Ui.close();
                    } else {
                        root.state = "fail"; root.status = "「" + d.text + "」 どれですか？";
                        root.candidates = r.top;
                    }
                }
            }
        }
        onExited: { if (root.state === "listening") { root.state = "fail"; root.status = "聞き取れませんでした"; } clear.restart(); }
    }
    Timer { id: clear; interval: 6000; onTriggered: if (!listen.running && root.candidates.length === 0) { root.state = ""; root.status = ""; } }
    Process { id: prep; command: ["theta-voice", "readings"] }

    FileView {
        path: root.file
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.readings = JSON.parse(text()); } catch (e) {} }
    }
}
