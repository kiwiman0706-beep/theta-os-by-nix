import QtQuick
import Quickshell

// 予定（GNOME オンラインアカウントの Google カレンダーなどを evolution-data-server 経由で）。
//   view: "agenda" … 今日から days 日分を日ごとに並べる
//   view: "month"  … 月の表。日を押すとその日の予定が下に出る
// 予定を押すと、その日を Google カレンダー（ブラウザ）で開く。書き込みはブラウザに任せる。
// 予定は Accounts がまとめて読んで取っておくので、月を変えてもすぐ出る。󰃭 で出す暦を選ぶ（~/.config/theta/calendars.json）
Item {
    id: root
    property var conf: ({})
    readonly property bool month: (conf.view ?? "agenda") === "month"
    readonly property int days: conf.days ?? 3

    // ── 範囲
    function startOfDay(d) { return new Date(d.getFullYear(), d.getMonth(), d.getDate()); }
    function addDays(d, n) { return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n); }
    function key(d) { return d.getFullYear() + "-" + Sys.pad(d.getMonth() + 1) + "-" + Sys.pad(d.getDate()); }
    function fromKey(k) { const p = k.split("-"); return new Date(+p[0], +p[1] - 1, +p[2]); }

    property date today: startOfDay(Sys.now)
    property date shownMonth: new Date(today.getFullYear(), today.getMonth(), 1)
    property string selected: key(today)
    readonly property date gridStart: addDays(shownMonth, -shownMonth.getDay())
    readonly property date rangeStart: month ? gridStart : today
    readonly property date rangeEnd: month ? addDays(gridStart, 42) : addDays(today, days)
    readonly property int s: Math.floor(rangeStart.getTime() / 1000)
    readonly property int e: Math.floor(rangeEnd.getTime() / 1000)

    // 始まりと終わりが両方そろってから読む（片方だけ変わった途中の範囲で読まない）
    readonly property string range: s + "-" + e
    // 開いたときに、取ってある分を読み直す（速い。Google との同期は Accounts が裏で 15 分ごと）
    Component.onCompleted: { Accounts.refreshStatus(); Accounts.reloadAll(); }
    property bool picking: false              // 暦を選ぶ板を出しているか

    // ── 日ごとに振り分け（終日は日付で、時刻つきは始まりから終わりまでの各日へ）
    readonly property var byDay: {
        Accounts.eventStamp;
        const list = Accounts.events(s, e) ?? [];
        const m = {};
        const put = (k, ev) => { (m[k] = m[k] ?? []).push(ev); };
        for (const ev of list) {
            if (ev.allDay && ev.date) {
                let d = fromKey(ev.date);
                const last = ev.endDate && ev.endDate > ev.date ? fromKey(ev.endDate) : addDays(d, 1);
                for (; d < last; d = addDays(d, 1)) put(key(d), ev);
            } else {
                let d = startOfDay(new Date(ev.start * 1000));
                const last = new Date(Math.max(ev.start, ev.end - 1) * 1000);
                for (; d <= last; d = addDays(d, 1)) put(key(d), ev);
            }
        }
        return m;
    }
    readonly property bool loading: { Accounts.eventStamp; return Accounts.events(s, e) === null; }

    function hm(t) { const d = new Date(t * 1000); return Sys.pad(d.getHours()) + ":" + Sys.pad(d.getMinutes()); }
    function when(ev) { return ev.allDay ? "ALL DAY" : hm(ev.start) + " – " + hm(ev.end); }
    function dayLabel(d) {
        const diff = Math.round((d - today) / 86400000);
        const w = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][d.getDay()];
        const name = diff === 0 ? "TODAY" : diff === 1 ? "TOMORROW" : w;
        return name + "   " + Sys.pad(d.getMonth() + 1) + "." + Sys.pad(d.getDate()) + (diff <= 1 ? "  " + w : "");
    }
    function openDay(k) { const p = k.split("-"); Accounts.open("https://calendar.google.com/calendar/r/day/" + p[0] + "/" + (+p[1]) + "/" + (+p[2])); }

    // ── 予定 1 件
    component EventRow: MouseArea {
        id: er
        required property var ev
        required property string day
        width: parent ? parent.width : 0
        height: 40
        hoverEnabled: true
        onClicked: root.openDay(day)
        Rectangle { anchors.fill: parent; color: er.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : Qt.rgba(1, 1, 1, 0.025) }
        Rectangle { width: 3; height: parent.height - 10; anchors.verticalCenter: parent.verticalCenter; x: 4; color: er.ev.color || Theme.accent }
        Text {
            id: tm
            x: 14; width: 112
            anchors.verticalCenter: parent.verticalCenter
            text: root.when(er.ev)
            color: Theme.muted
            font { family: Theme.mono; pixelSize: 11; letterSpacing: 1 }
        }
        Column {
            anchors { left: tm.right; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            Text { width: parent.width; text: er.ev.title || "(no title)"; color: Theme.fg; elide: Text.ElideRight; font { family: Theme.ui; pixelSize: 13 } }
            Text { width: parent.width; visible: er.ev.location !== ""; text: er.ev.location; color: Theme.faint; elide: Text.ElideRight; font { family: Theme.ui; pixelSize: 11 } }
        }
    }
    component Btn: MouseArea {
        id: b
        property string label
        width: Math.max(28, t.implicitWidth + 16); height: 24
        hoverEnabled: true
        Rectangle { anchors.fill: parent; color: b.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : "transparent"; border { width: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) } }
        Text { id: t; anchors.centerIn: parent; text: b.label; color: Theme.fg; font { family: "JetBrainsMono Nerd Font"; pixelSize: 12 } }
    }

    // ── つないでいないとき
    Row {
        id: connectBar
        visible: Accounts.checked && !Accounts.hasCalendar
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        height: visible ? 30 : 0
        spacing: 10
        Text { anchors.verticalCenter: parent.verticalCenter; text: "NO ONLINE CALENDAR"; color: Theme.faint; font { family: Theme.mono; pixelSize: 11; letterSpacing: 1 } }
        Btn { anchors.verticalCenter: parent.verticalCenter; label: "CONNECT ACCOUNT"; onClicked: Accounts.setup() }
    }

    // ── 予定表（今日から数日）
    Item {
        id: agendaHead
        visible: !root.month
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: visible ? 28 : 0
        Text { anchors.verticalCenter: parent.verticalCenter; text: Accounts.syncing ? "SYNCING…" : ""; color: Theme.faint; font { family: Theme.mono; pixelSize: 10; letterSpacing: 1 } }
        Btn { anchors { right: parent.right; verticalCenter: parent.verticalCenter } label: "󰃭"; onClicked: root.picking = !root.picking }
    }
    ListView {
        id: agenda
        visible: !root.month
        anchors { fill: parent; topMargin: agendaHead.height; bottomMargin: connectBar.height }
        clip: true
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        model: root.month ? 0 : root.days
        delegate: Column {
            id: dayCol
            required property int index
            readonly property date d: root.addDays(root.today, index)
            readonly property string k: root.key(d)
            readonly property var evs: root.byDay[k] ?? []
            width: agenda.width
            spacing: 3
            Item {
                width: parent.width; height: 24
                Text { anchors.verticalCenter: parent.verticalCenter; text: root.dayLabel(dayCol.d); color: dayCol.index === 0 ? Theme.accent : Theme.muted; font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 } }
                Rectangle { anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) }
            }
            Repeater { model: dayCol.evs; delegate: EventRow { required property var modelData; ev: modelData; day: dayCol.k } }
            Text {
                visible: dayCol.evs.length === 0
                leftPadding: 14; height: 26; verticalAlignment: Text.AlignVCenter
                text: root.loading ? "…" : "—"
                color: Theme.faint
                font { family: Theme.mono; pixelSize: 12 }
            }
        }
    }

    // ── 月の表
    Column {
        id: mon
        visible: root.month
        anchors { fill: parent; bottomMargin: connectBar.height }
        spacing: 6

        Item {
            width: parent.width; height: 28
            Btn { id: prev; anchors.verticalCenter: parent.verticalCenter; label: "󰅁"; onClicked: root.shownMonth = new Date(root.shownMonth.getFullYear(), root.shownMonth.getMonth() - 1, 1) }
            Text {
                anchors.centerIn: parent
                text: root.shownMonth.getFullYear() + "." + Sys.pad(root.shownMonth.getMonth() + 1)
                color: Theme.accent
                font { family: Theme.display; pixelSize: 18; letterSpacing: 2 }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 6
                Btn { label: "󰃭"; onClicked: root.picking = !root.picking }
                Btn { label: "TODAY"; onClicked: { root.shownMonth = new Date(root.today.getFullYear(), root.today.getMonth(), 1); root.selected = root.key(root.today); } }
                Btn { label: "󰅂"; onClicked: root.shownMonth = new Date(root.shownMonth.getFullYear(), root.shownMonth.getMonth() + 1, 1) }
            }
        }
        Row {
            Repeater {
                model: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
                delegate: Text {
                    required property string modelData
                    required property int index
                    width: mon.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: index === 0 ? Qt.rgba(0.85, 0.45, 0.45, 1) : index === 6 ? Qt.rgba(0.5, 0.65, 0.9, 1) : Theme.faint
                    font { family: Theme.mono; pixelSize: 10; letterSpacing: 1 }
                }
            }
        }
        Grid {
            id: grid
            columns: 7
            readonly property real cellH: Math.max(44, Math.min(78, (mon.height - 34 - 20 - 150) / 6))
            Repeater {
                model: 42
                delegate: MouseArea {
                    id: cell
                    required property int index
                    readonly property date d: root.addDays(root.gridStart, index)
                    readonly property string k: root.key(d)
                    readonly property var evs: root.byDay[k] ?? []
                    readonly property bool inMonth: d.getMonth() === root.shownMonth.getMonth()
                    readonly property bool isToday: k === root.key(root.today)
                    width: mon.width / 7; height: grid.cellH
                    hoverEnabled: true
                    onClicked: root.selected = k
                    onDoubleClicked: root.openDay(k)
                    Rectangle {
                        anchors { fill: parent; margins: 1 }
                        color: root.selected === cell.k ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                             : cell.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, cell.inMonth ? 0.025 : 0)
                        border { width: cell.isToday ? 1 : 0; color: Theme.accent }
                    }
                    Text {
                        x: 6; y: 3
                        text: cell.d.getDate()
                        color: cell.isToday ? Theme.accent : cell.inMonth ? Theme.fg : Theme.faint
                        opacity: cell.inMonth ? 1 : 0.5
                        font { family: Theme.mono; pixelSize: 12 }
                    }
                    Column {
                        x: 4; y: 20; width: parent.width - 8
                        spacing: 2
                        Repeater {
                            model: cell.evs.slice(0, Math.max(1, Math.floor((grid.cellH - 22) / 13)))
                            delegate: Text {
                                required property var modelData
                                width: parent.width
                                text: modelData.title
                                color: modelData.color || Theme.accent
                                elide: Text.ElideRight
                                font { family: Theme.ui; pixelSize: 10 }
                            }
                        }
                    }
                }
            }
        }
        // 選んだ日の予定
        Item {
            width: parent.width; height: 22
            Text { anchors.verticalCenter: parent.verticalCenter; text: root.dayLabel(root.fromKey(root.selected)); color: Theme.muted; font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 } }
            Rectangle { anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) }
        }
        ListView {
            width: parent.width
            height: mon.height - y
            clip: true
            spacing: 3
            boundsBehavior: Flickable.StopAtBounds
            model: root.byDay[root.selected] ?? []
            delegate: EventRow { required property var modelData; ev: modelData; day: root.selected }
            Text { visible: parent.count === 0; leftPadding: 14; y: 6; text: root.loading ? "…" : "—"; color: Theme.faint; font { family: Theme.mono; pixelSize: 12 } }
        }
    }

    // ── 出す暦を選ぶ板（󰃭）
    MouseArea {
        anchors.fill: parent
        visible: root.picking
        onClicked: root.picking = false
        Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.35) }
        Chamfer {
            anchors { top: parent.top; topMargin: 34; right: parent.right }
            width: Math.min(parent.width, 340)
            height: Math.min(parent.height - 40, pick.implicitHeight + 24)
            cut: 10; strokeWidth: 1; stroke: Theme.accent; fill: Theme.glass
            MouseArea { anchors.fill: parent }
            Flickable {
                anchors { fill: parent; margins: 12 }
                contentHeight: pick.implicitHeight
                clip: true
                Column {
                    id: pick
                    width: parent.width
                    spacing: 4
                    Text { text: "CALENDARS"; color: Theme.accent; font { family: Theme.mono; pixelSize: 11; letterSpacing: 2 } }
                    Text {
                        visible: Accounts.calendars.length === 0
                        width: parent.width; wrapMode: Text.Wrap
                        text: "暦を読んでいます…"
                        color: Theme.faint; font { family: Theme.ui; pixelSize: 12 }
                    }
                    Repeater {
                        model: Accounts.calendars
                        delegate: MouseArea {
                            id: c
                            required property var modelData
                            readonly property bool on: { Accounts.eventStamp; return !Accounts.hidden.includes(modelData.uid); }
                            width: pick.width; height: 34
                            hoverEnabled: true
                            onClicked: Accounts.toggleCalendar(modelData.uid)
                            Rectangle { anchors.fill: parent; color: c.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent" }
                            Rectangle {
                                x: 8; anchors.verticalCenter: parent.verticalCenter
                                width: 14; height: 14
                                color: c.on ? (c.modelData.color || Theme.accent) : "transparent"
                                border { width: 1.5; color: c.modelData.color || Theme.accent }
                                Text { anchors.centerIn: parent; visible: c.on; text: "✓"; color: "#ffffff"; font.pixelSize: 10 }
                            }
                            Column {
                                x: 32; width: parent.width - 40
                                anchors.verticalCenter: parent.verticalCenter
                                Text { width: parent.width; elide: Text.ElideRight; text: c.modelData.name; color: c.on ? Theme.fg : Theme.faint; font { family: Theme.ui; pixelSize: 13 } }
                                Text { visible: (c.modelData.account ?? "") !== ""; width: parent.width; elide: Text.ElideRight; text: c.modelData.account ?? ""; color: Theme.faint; font { family: Theme.mono; pixelSize: 9 } }
                            }
                        }
                    }
                    Btn { label: Accounts.syncing ? "SYNCING…" : "󰑓  SYNC NOW"; onClicked: Accounts.sync() }
                }
            }
        }
    }
}
