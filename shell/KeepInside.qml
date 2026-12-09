import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// 浮いた窓が、上下左右のバーの下（予約された所）に開いたら、内側へずらす。
// X11 のアプリ（Synology Drive など）は、開いたあとで自分で (0,0) を指定し直すので、Hyprland の windowrule（center）では止められない。
// 見るのは開いてすぐの窓だけ（自分でドラッグして動かした窓には手を出さない）。
Scope {
    id: keep
    readonly property int margin: 8
    property var fresh: ({})   // 開いたばかりの窓：address → 開いた時刻（ms）

    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name !== "openwindow") return;
            const f = Object.assign({}, keep.fresh);
            f["0x" + ev.data.split(",")[0]] = Date.now();
            keep.fresh = f;
            // X11 のアプリは少し遅れて位置を決め直すので、2 回見る
            firstLook.restart();
            secondLook.restart();
        }
    }
    Timer { id: firstLook; interval: 300; onTriggered: keep.look() }
    Timer { id: secondLook; interval: 1200; onTriggered: keep.look() }

    function look() { if (!query.running) query.running = true; }

    Process {
        id: query
        command: ["sh", "-c", "hyprctl -j monitors; printf '\\n@@THETA@@\\n'; hyprctl -j clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("@@THETA@@");
                if (parts.length !== 2) return;
                try { keep.fix(JSON.parse(parts[0]), JSON.parse(parts[1])); } catch (e) { console.warn("theta: KeepInside", e); }
            }
        }
    }

    function fix(mons, clients) {
        const now = Date.now();
        const f = {};
        for (const a in fresh) if (now - fresh[a] < 2000) f[a] = fresh[a]; // 2 秒より前に開いた窓はもう見ない
        fresh = f;
        for (const c of clients) {
            if (!(c.address in f) || !c.floating || c.fullscreen || !c.mapped) continue;
            if ((c.workspace?.name ?? "").startsWith("special:")) continue;
            const m = mons.find(x => x.id === c.monitor);
            if (!m) continue;
            // モニターの論理の大きさ（回転と倍率を戻す）
            const rot = (m.transform % 2) === 1;
            const lw = Math.round((rot ? m.height : m.width) / m.scale);
            const lh = Math.round((rot ? m.width : m.height) / m.scale);
            const r = m.reserved ?? [0, 0, 0, 0]; // 左・上・右・下
            const x0 = m.x + r[0] + margin, y0 = m.y + r[1] + margin;
            const x1 = m.x + lw - r[2] - margin, y1 = m.y + lh - r[3] - margin;
            const w = Math.min(c.size[0], x1 - x0), h = Math.min(c.size[1], y1 - y0);
            const x = Math.max(x0, Math.min(c.at[0], x1 - w));
            const y = Math.max(y0, Math.min(c.at[1], y1 - h));
            if (w !== c.size[0] || h !== c.size[1])
                Hyprland.dispatch("resizewindowpixel exact " + w + " " + h + ",address:" + c.address);
            if (x !== c.at[0] || y !== c.at[1])
                Hyprland.dispatch("movewindowpixel exact " + x + " " + y + ",address:" + c.address);
        }
    }
}
