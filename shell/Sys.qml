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
    property int disk: 0
    property string uptime: "--"
    property string host: ""
    property string kernel: ""
    property string net: ""
    property string tailnet: ""
    readonly property string user: Quickshell.env("USER") ?? ""
    property var prev: null

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    Process {
        id: proc
        command: ["sh", "-c", "cat /proc/stat /proc/meminfo; echo UPTIME $(cut -d' ' -f1 /proc/uptime); echo HOST $(cat /proc/sys/kernel/hostname); echo KERNEL $(cat /proc/sys/kernel/osrelease); echo NET $(ip -4 -o addr show scope global 2>/dev/null | grep -v tailscale | awk '{print $2, $4; exit}'); echo TS $(tailscale ip -4 2>/dev/null | head -n 1); df -P / | tail -1"]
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
        for (const l of lines) {
            if (l.startsWith("UPTIME ")) {
                const sec = Math.floor(Number(l.split(" ")[1]));
                const dd = Math.floor(sec / 86400), hh = Math.floor(sec % 86400 / 3600), mm = Math.floor(sec % 3600 / 60);
                uptime = (dd > 0 ? dd + "d " : "") + pad(hh) + ":" + pad(mm);
            } else if (l.startsWith("KERNEL ")) {
                kernel = l.slice(7).trim();
            } else if (l.startsWith("TS")) {
                tailnet = l.slice(2).trim();
            } else if (l.startsWith("NET")) {
                net = l.slice(3).trim();
            } else if (l.startsWith("HOST ")) {
                host = l.slice(5).trim();
            } else if (/\s\/$/.test(l.trim())) {
                const pct = l.trim().split(/\s+/)[4];
                if (pct) disk = parseInt(pct);
            }
        }
    }

    function pad(n) { return (n < 10 ? "0" : "") + n; }
}
