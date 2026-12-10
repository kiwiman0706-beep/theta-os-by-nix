pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// GNOME オンラインアカウント（Google など）の予定とメール。読むのは theta-accounts（JSON を返す）。
// 前回の結果を持っておき、ドロワーを開いた瞬間はそれを見せ、裏で読み直す。
Singleton {
    id: root

    property var accounts: []                 // status：[{provider, identity, calendar, mail, contacts, attention}]
    readonly property bool hasCalendar: accounts.some(a => a.calendar)
    readonly property bool hasMail: accounts.some(a => a.mail)
    readonly property bool hasContacts: accounts.some(a => a.contacts)
    property bool checked: false              // status を一度でも読めたか

    property var mail: []                     // [{account, unread, messages:[…], inbox, error}]
    readonly property int unread: mail.reduce((n, a) => n + (a.unread ?? 0), 0)
    property bool mailBusy: false
    property string mailError: ""

    property var people: []                   // [{uid, name, emails, phones, org, title, starred, face}]
    property bool peopleBusy: false
    function refreshPeople() { if (!peopleP.running) { peopleBusy = true; peopleP.running = true; } }
    Process {
        id: peopleP
        command: ["theta-accounts", "contacts"]
        stdout: StdioCollector { onStreamFinished: { const d = root.parse(text); root.peopleBusy = false; if (d.people) root.people = d.people; } }
        onExited: root.peopleBusy = false
    }

    function setup() { Ui.close(); Quickshell.execDetached(["theta-accounts"]); }
    function open(url) { Ui.close(); Quickshell.execDetached(["xdg-open", url]); }

    function refreshStatus() { if (!st.running) st.running = true; }
    function refreshMail(max) {
        if (mailP.running) return;
        mailP.command = ["theta-accounts", "mail", String(max ?? 20)];
        mailBusy = true;
        mailP.running = true;
    }

    // ── 予定：広い範囲（前 2 か月〜先 13 か月）をまとめて 1 回で読み、手元（~/.cache/theta/events.json）にも取っておく。
    //    月を変えても読み直さず、取ってある分から出す（範囲の外に出たときだけ、その周りを読む）
    property var windows: []                  // [{start, end, events}]
    property var calendars: []                // [{uid, name, color, account}]
    property int eventStamp: 0                // 変わったら増える（見ている側の再計算用）
    property var hidden: []                   // 出さない暦の uid（~/.config/theta/calendars.json）
    readonly property string home: Quickshell.env("HOME") ?? ""

    function events(start, end) {
        const w = windows.find(w => w.start <= start && w.end >= end);
        if (!w) { refreshEvents(start - 62 * 86400, end + 62 * 86400); return null; }
        return w.events.filter(e => e.end >= start && e.start < end && !hidden.includes(e.cal));
    }
    function refreshEvents(start, end) {
        const key = start + "-" + end;
        if (pending[key]) return;
        pending[key] = true;
        evComp.createObject(root, { key: key, start: start, end: end, command: ["theta-accounts", "events", String(start), String(end)] });
    }
    property var pending: ({})
    function mainRange() {
        const n = new Date();
        return [Math.floor(new Date(n.getFullYear(), n.getMonth() - 2, 1).getTime() / 1000),
                Math.floor(new Date(n.getFullYear(), n.getMonth() + 14, 1).getTime() / 1000)];
    }
    function reloadAll() {                    // 取ってある範囲を全部読み直す（同期のあとなど）
        const r = mainRange();
        refreshEvents(r[0], r[1]);
        for (const w of windows) if (w.start !== r[0] || w.end !== r[1]) refreshEvents(w.start, w.end);
    }
    function putWindow(start, end, evs, cals) {
        const ws = windows.filter(w => !(w.start >= start && w.end <= end));   // 中に入る古い範囲は捨てる
        ws.push({ start: start, end: end, events: evs });
        windows = ws;
        if (cals && cals.length) calendars = cals;
        eventStamp++;
        const r = mainRange();
        if (start === r[0] && end === r[1]) cacheFile.setText(JSON.stringify({ start: start, end: end, events: evs, calendars: calendars }));
    }
    FileView {
        id: cacheFile
        path: root.home + "/.cache/theta/events.json"
        atomicWrites: true
        onLoaded: {
            const d = root.parse(text());
            if (d.events && root.windows.length === 0) {
                root.windows = [{ start: d.start, end: d.end, events: d.events }];
                root.calendars = d.calendars ?? [];
                root.eventStamp++;
            }
        }
    }
    // 出さない暦
    FileView {
        id: calConf
        path: root.home + "/.config/theta/calendars.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { const d = root.parse(text()); root.hidden = d.hidden ?? []; root.eventStamp++; }
    }
    function toggleCalendar(uid) {
        hidden = hidden.includes(uid) ? hidden.filter(u => u !== uid) : hidden.concat([uid]);
        eventStamp++;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$HOME/.config/theta" && printf "%s" "$1" > "$HOME/.config/theta/calendars.json"', "sh", JSON.stringify({ hidden: hidden })]);
    }

    // ── 同期（Google などとのやり取り。遅いので裏で）。起きて 15 秒後と、その後 15 分ごと。終わったら読み直す
    property bool syncing: false
    function sync() { if (!syncP.running) { syncing = true; syncP.running = true; } }
    Process {
        id: syncP
        command: ["theta-accounts", "sync"]
        onExited: { root.syncing = false; root.reloadAll(); root.refreshPeople(); }
    }
    Timer { interval: 15000; running: true; onTriggered: root.sync() }
    Timer { interval: 15 * 60 * 1000; running: true; repeat: true; onTriggered: root.sync() }
    Component.onCompleted: { const r = mainRange(); refreshEvents(r[0], r[1]); }

    function parse(text) { try { return JSON.parse(text); } catch (e) { return { error: "no data" }; } }

    Process {
        id: st
        command: ["theta-accounts", "status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: { const d = root.parse(text); root.accounts = d.accounts ?? []; root.checked = true; }
        }
    }
    Process {
        id: mailP
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text);
                root.mailBusy = false;
                root.mailError = d.error ?? "";
                if (d.accounts) root.mail = d.accounts;
            }
        }
        onExited: mailBusy = false
    }
    Component {
        id: evComp
        Process {
            id: p
            property string key
            property int start
            property int end
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    const d = root.parse(text);
                    if (d.events) root.putWindow(p.start, p.end, d.events, d.calendars);
                    delete root.pending[p.key];
                    p.destroy();
                }
            }
        }
    }
}
