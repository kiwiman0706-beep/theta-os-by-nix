pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// GNOME オンラインアカウント（Google など）の予定とメール。読むのは theta-accounts（JSON を返す）。
// 前回の結果を持っておき、ドロワーを開いた瞬間はそれを見せ、裏で読み直す。
Singleton {
    id: root

    property var accounts: []                 // status：[{provider, identity, calendar, mail, attention}]
    readonly property bool hasCalendar: accounts.some(a => a.calendar)
    readonly property bool hasMail: accounts.some(a => a.mail)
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

    property var eventCache: ({})             // "start-end" → events
    property int eventStamp: 0                // 読み直したら増える（見ている側の再計算用）

    function setup() { Ui.close(); Quickshell.execDetached(["theta-accounts"]); }
    function open(url) { Ui.close(); Quickshell.execDetached(["xdg-open", url]); }

    function refreshStatus() { if (!st.running) st.running = true; }
    function refreshMail(max) {
        if (mailP.running) return;
        mailP.command = ["theta-accounts", "mail", String(max ?? 20)];
        mailBusy = true;
        mailP.running = true;
    }
    // 予定は範囲ごとに 1 本ずつ（同じ範囲を同時に二重には読まない）
    function events(start, end) { return eventCache[start + "-" + end] ?? null; }
    function refreshEvents(start, end) {
        const key = start + "-" + end;
        if (pending[key]) return;
        pending[key] = true;
        evComp.createObject(root, { key: key, command: ["theta-accounts", "events", String(start), String(end)] });
    }
    property var pending: ({})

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
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    const d = root.parse(text);
                    if (d.events) {
                        const c = Object.assign({}, root.eventCache);
                        c[p.key] = d.events;
                        root.eventCache = c;
                        root.eventStamp++;
                    }
                    delete root.pending[p.key];
                    p.destroy();
                }
            }
        }
    }
}
