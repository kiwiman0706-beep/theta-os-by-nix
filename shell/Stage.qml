pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// ステージマネージャ（Mac と同じ考え方）：今使っているアプリだけを真ん中に出し、ほかのアプリは左の列（StageStrip）に縮小図で並べる。
//   入れ替え：左の束を押す／ドックで押す／Alt+Tab などでほかのアプリに移る／新しいアプリを開く
//   しまう場所：デスクトップごとの見えないワークスペース（special:stage<番号>）。切ると全部元のデスクトップに戻る
//   窓の並びは変えない（左に列の分だけ余白を足すだけ。浮かせたり大きさを変えたりしない）
Singleton {
    id: st
    property bool on: false
    // デスクトップごとの「今のアプリ」（class）
    property var stageApp: ({})
    // 左の列の並び（最近使った順の class）
    property var recent: []
    readonly property int stripW: 200
    property string savedGaps: ""

    function wsId() { return Hyprland.focusedWorkspace?.id ?? 1; }
    function hideName(id) { return "special:stage" + id; }
    function cls(t) { return t?.lastIpcObject?.class ?? t?.wayland?.appId ?? ""; }
    function addr(t) { const a = String(t.address ?? ""); return a.startsWith("0x") ? a : "0x" + a; }
    function wsName(t) { return t?.workspace?.name ?? ""; }

    // 左の列に出すもの：今のデスクトップでしまってある窓を、アプリごとの束に
    function groups(id) {
        const hidden = Hyprland.toplevels.values.filter(t => wsName(t) === hideName(id));
        const by = {};
        for (const t of hidden) { const c = cls(t); (by[c] = by[c] ?? []).push(t); }
        const keys = Object.keys(by).sort((a, b) => {
            const ia = recent.indexOf(a), ib = recent.indexOf(b);
            return (ia < 0 ? 999 : ia) - (ib < 0 ? 999 : ib);
        });
        return keys.map(k => ({ cls: k, wins: by[k] }));
    }

    function touch(c) {
        const r = recent.filter(x => x !== c);
        r.unshift(c);
        recent = r.slice(0, 20);
    }

    // 今のデスクトップで、c 以外のアプリの窓をしまう
    function hideOthers(c) {
        const id = wsId();
        for (const t of Hyprland.toplevels.values)
            if (t.workspace?.id === id && cls(t) !== c)
                Hyprland.dispatch("movetoworkspacesilent " + hideName(id) + ",address:" + addr(t));
    }

    // アプリ c を真ん中へ（今のアプリは左の列へ）
    function bring(c) {
        const id = wsId();
        const cur = stageApp[String(id)];
        if (cur) touch(cur);
        let first = null;
        for (const t of Hyprland.toplevels.values)
            if (wsName(t) === hideName(id) && cls(t) === c) {
                Hyprland.dispatch("movetoworkspacesilent " + id + ",address:" + addr(t));
                first = first ?? t;
            }
        setApp(id, c);
        hideOthers(c);
        if (first) Hyprland.dispatch("focuswindow address:" + addr(first));
        closeSpecialT.restart();
    }
    function setApp(id, c) { const m = Object.assign({}, stageApp); m[String(id)] = c; stageApp = m; }

    function enable() {
        if (on) return;
        gapsGet.running = true; // 今の余白を控えてから、左に列の分を足す
    }
    function start(gaps) {
        savedGaps = gaps;
        const g = gaps.split(/[\s,]+/).map(x => parseInt(x)).filter(x => !isNaN(x));
        const [t, r, b, l] = g.length === 4 ? g : g.length === 1 ? [g[0], g[0], g[0], g[0]] : [10, 10, 10, 10];
        // 4 つの値はカンマで区切る（空白で区切ると hyprctl は ok と返すのに効かない）
        Hyprland.dispatch("exec hyprctl keyword general:gaps_out '" + [t, r, b, l + stripW].join(",") + "'");
        on = true;
        const c = cls(Hyprland.activeToplevel);
        if (c) { setApp(wsId(), c); hideOthers(c); }
    }
    function disable() {
        if (!on) return;
        on = false;
        for (const t of Hyprland.toplevels.values) {
            const m = wsName(t).match(/^special:stage(\d+)$/);
            if (m) Hyprland.dispatch("movetoworkspacesilent " + m[1] + ",address:" + addr(t));
        }
        if (savedGaps !== "") Hyprland.dispatch("exec hyprctl keyword general:gaps_out '" + savedGaps.trim().split(/[\s,]+/).join(",") + "'");
        stageApp = ({});
        closeSpecialT.restart();
    }
    function toggle() { if (on) disable(); else enable(); }

    Process {
        id: gapsGet
        command: ["hyprctl", "getoption", "general:gaps_out", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let g = "10 10 10 10";
                try { const o = JSON.parse(text); g = o.custom ?? String(o.int ?? 10); } catch (e) {}
                st.start(g.trim());
            }
        }
    }

    // ドックなどから、しまってある窓を直接開くと、見えないワークスペースが重なって出る。移したあとに閉じる
    Timer {
        id: closeSpecialT
        interval: 90
        onTriggered: {
            Hyprland.refreshMonitors();
            reopenCheck.restart();
        }
    }
    Timer {
        id: reopenCheck
        interval: 60
        onTriggered: {
            const sp = Hyprland.focusedMonitor?.lastIpcObject?.specialWorkspace?.name ?? "";
            if (sp.startsWith("special:stage")) Hyprland.dispatch("togglespecialworkspace " + sp.slice(8));
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (!st.on) return;
            if (ev.name === "openwindow") {
                // 新しく開いたアプリが今のアプリと違えば、それを真ん中に
                const p = (ev.data ?? "").split(",");
                const ws = p[1] ?? "", c = p[2] ?? "";
                const id = st.wsId();
                if (String(ws) === String(Hyprland.focusedWorkspace?.name ?? id) && c && c !== st.stageApp[String(id)]) {
                    const cur = st.stageApp[String(id)];
                    if (cur) st.touch(cur);
                    st.setApp(id, c);
                    hideT.c = c; hideT.restart();
                }
            } else if (ev.name === "activewindowv2") {
                const a = (ev.data ?? "").trim();
                if (a === "") return;
                const t = Hyprland.toplevels.values.find(x => st.addr(x) === (a.startsWith("0x") ? a : "0x" + a));
                if (!t) return;
                const c = st.cls(t);
                const id = st.wsId();
                if (st.wsName(t).startsWith("special:stage")) st.bring(c);           // しまってある窓が選ばれた
                else if (t.workspace?.id === id && c !== st.stageApp[String(id)]) {  // 真ん中にいる別のアプリへ移った
                    const cur = st.stageApp[String(id)];
                    if (cur) st.touch(cur);
                    st.setApp(id, c);
                    st.hideOthers(c);
                }
            }
        }
    }
    Timer { id: hideT; property string c: ""; interval: 120; onTriggered: { Hyprland.refreshToplevels(); st.hideOthers(c); } }
}
