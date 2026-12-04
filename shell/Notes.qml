pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// 通知の控え（SECURED ではシェル自身が通知を受け取る。AgencyNotifs.qml が受け口）。
//   list   … 新しい順の履歴（最大 100 件）。下のバーのベルから一覧を開く
//   popups … いま右下に出している通知（key の並び）
//   quiet  … 通知を止める（一覧には残る。緊急のものだけは出す）
Singleton {
    id: root
    property var list: []
    property var popups: []
    property bool quiet: false
    property int unseen: 0          // 一覧を開いてから届いた数（ベルの数字）
    property int seq: 0
    readonly property var live: ({}) // key → Notification（まだ相手が生きているもの。操作ボタン用）

    function add(n) {
        const key = ++seq;
        n.tracked = true;
        live[key] = n;
        const e = {
            key: key,
            app: n.appName || "",
            icon: n.appIcon || "",
            image: n.image || "",
            summary: n.summary || "",
            body: (n.body || "").replace(/<[^>]*>/g, ""),
            time: Date.now(),
            urgency: n.urgency,               // 0 低 / 1 普通 / 2 緊急
            actions: (n.actions || []).filter(a => a.identifier !== "default").map(a => ({ id: a.identifier, text: a.text })),
            hasDefault: (n.actions || []).some(a => a.identifier === "default"),
            timeout: n.expireTimeout,
        };
        n.closed.connect(() => { delete live[key]; hide(key); });
        list = [e].concat(list).slice(0, 200);
        keep.restart();
        if (!quiet || n.urgency === 2) popups = popups.concat([key]).slice(-4);
        unseen++;
    }
    function find(key) { return list.find(e => e.key === key) ?? null; }
    function hide(key) { if (popups.includes(key)) popups = popups.filter(k => k !== key); }
    // 押した：既定の操作（無ければ何もしない）をして閉じる
    function activate(key, actionId) {
        const n = live[key];
        if (n) {
            const id = actionId ?? "default";
            const a = (n.actions || []).find(x => x.identifier === id);
            if (a) a.invoke();
            n.dismiss();
        }
        hide(key);
    }
    function remove(key) {
        const n = live[key];
        if (n) n.dismiss();
        hide(key);
        list = list.filter(e => e.key !== key);
        keep.restart();
    }
    function clear() {
        for (const k in live) live[k].dismiss();
        list = []; popups = [];
        keep.restart();
    }
    function seen() { unseen = 0; }

    // ── 控えをファイルに残す（再起動しても、端のタブの「通知」の一覧が消えないように）
    readonly property string file: (Quickshell.env("XDG_STATE_HOME") || ((Quickshell.env("HOME") ?? "") + "/.local/state")) + "/theta/notes.json"
    Timer {
        id: keep
        interval: 1500
        onTriggered: {
            const rows = root.list.map(e => Object.assign({}, e, { image: (e.image || "").startsWith("image://") ? "" : e.image, actions: [] }));
            Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1.tmp" && mv "$1.tmp" "$1"', "sh", root.file, JSON.stringify(rows)]);
        }
    }
    FileView {
        path: root.file
        onLoaded: {
            try {
                const rows = JSON.parse(text());
                if (Array.isArray(rows) && root.list.length === 0) {
                    root.list = rows;
                    root.seq = rows.reduce((m, e) => Math.max(m, e.key || 0), 0);
                }
            } catch (e) {}
        }
    }
    // 条件（Theta Home Hatch の NoticeRules と同じ）：アプリ（空ならどれでも）・含む言葉（どれか。空ならどれでも）・除く言葉
    function matches(e, rule) {
        const n = s => Voice.normalize(s);
        const apps = rule.apps ?? [], inc = rule.include ?? [], exc = rule.exclude ?? [];
        if (apps.length && !apps.some(a => n(e.app).includes(n(a)))) return false;
        const body = n(e.summary + "\n" + e.body);
        if (exc.some(w => w && body.includes(n(w)))) return false;
        return inc.length === 0 || inc.some(w => w && body.includes(n(w)));
    }
    function ago(t) {
        const s = Math.floor((Date.now() - t) / 1000);
        if (s < 60) return "NOW";
        if (s < 3600) return Math.floor(s / 60) + "m";
        const d = new Date(t);
        if (s < 86400) return Sys.pad(d.getHours()) + ":" + Sys.pad(d.getMinutes());
        return Sys.pad(d.getMonth() + 1) + "/" + Sys.pad(d.getDate());
    }
}
