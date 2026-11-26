pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// 時計と CPU・メモリ（/proc から 2 秒ごと）
Singleton {
    id: root

    readonly property date now: clock.date
    property int cpu: 0
    property int mem: 0
    property var prev: null

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    Process {
        id: proc
        command: ["cat", "/proc/stat", "/proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: proc.running = true
    }

    function parse(s) {
        const lines = s.split("\n");
        const cpuLine = lines.find(l => l.startsWith("cpu "));
        if (cpuLine) {
            const n = cpuLine.trim().split(/\s+/).slice(1).map(Number);
            const idle = n[3] + (n[4] || 0);
            const total = n.reduce((a, b) => a + b, 0);
            if (prev) {
                const dt = total - prev.total, di = idle - prev.idle;
                if (dt > 0) cpu = Math.round(100 * (dt - di) / dt);
            }
            prev = { total: total, idle: idle };
        }
        const get = k => {
            const l = lines.find(x => x.startsWith(k + ":"));
            return l ? Number(l.split(/\s+/)[1]) : 0;
        };
        const total = get("MemTotal"), avail = get("MemAvailable");
        if (total > 0) mem = Math.round(100 * (total - avail) / total);
    }

    function pad(n) { return (n < 10 ? "0" : "") + n; }
}
