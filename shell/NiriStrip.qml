import QtQuick
import Quickshell
import Quickshell.Io

// Niri のときだけ：上のバーの左の空きを「列の帯」にする
//   ・今のデスクトップの列（窓の縦の並び）を小さな札で並べ、今いる列を光らせる
//   ・指（やポインター）で左右になぞる → 列が流れる（左へなぞる → 右の列へ。タッチパッドと同じ向き）
//   ・札を押す → その列へ飛ぶ。ホイールでも 1 列ずつ動く
//   列の様子は niri msg -j event-stream で変わったときだけ読み直す
Item {
    id: strip
    property string screenName: ""
    property color accent: Theme.accent
    readonly property bool on: (Quickshell.env("NIRI_SOCKET") ?? "") !== ""
    visible: on

    property var cols: []   // [{ idx, title, focused }]
    property int stepPx: 36 // これだけなぞると 1 列動く

    function act(args) { Quickshell.execDetached(["niri", "msg", "action"].concat(args)); }

    // 変わったら読み直す（続けて来るときはまとめて 1 回）
    Process {
        running: strip.on
        command: ["niri", "msg", "-j", "event-stream"]
        stdout: SplitParser { onRead: _ => again.restart() }
        onExited: if (strip.on) revive.start()
    }
    Timer { id: revive; interval: 2000; onTriggered: { again.restart(); } }
    Timer { id: again; interval: 80; onTriggered: if (!reader.running) reader.running = true }
    Process {
        id: reader
        command: ["sh", "-c", "printf '{\"w\":'; niri msg -j windows; printf ',\"s\":'; niri msg -j workspaces; printf '}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d;
                try { d = JSON.parse(text); } catch (e) { return; }
                const ws = (d.s || []).find(s => s.output === strip.screenName && s.is_active);
                if (!ws) { strip.cols = []; return; }
                const m = {};
                for (const w of (d.w || [])) {
                    if (w.workspace_id !== ws.id || !w.layout || !w.layout.pos_in_scrolling_layout) continue;
                    const c = w.layout.pos_in_scrolling_layout[0];
                    if (!m[c]) m[c] = { idx: c, title: w.app_id || "", focused: false };
                    if (w.is_focused) m[c].focused = true;
                }
                strip.cols = Object.values(m).sort((a, b) => a.idx - b.idx);
            }
        }
    }
    Component.onCompleted: if (on) again.restart()

    // なぞる・押す・ホイール
    MouseArea {
        id: pad
        anchors.fill: parent
        property real lastX: 0
        property real acc: 0
        property bool moved: false
        onPressed: e => { lastX = e.x; acc = 0; moved = false; }
        onPositionChanged: e => {
            acc += e.x - lastX; lastX = e.x;
            while (acc <= -strip.stepPx) { strip.act(["focus-column-right"]); acc += strip.stepPx; moved = true; }
            while (acc >= strip.stepPx) { strip.act(["focus-column-left"]); acc -= strip.stepPx; moved = true; }
            if (Math.abs(acc) > 8) moved = true;
        }
        onClicked: e => {
            if (moved) return;
            const it = row.childAt(e.x - row.x, row.height / 2);
            if (it && it.col) strip.act(["focus-column", String(it.col.idx)]);
        }
        onWheel: w => {
            const d = w.angleDelta.x !== 0 ? -w.angleDelta.x : w.angleDelta.y;
            strip.act([d > 0 ? "focus-column-left" : "focus-column-right"]);
        }
    }

    Row {
        id: row
        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 4
        // 札が入りきらないときは細くする
        readonly property real w: strip.cols.length === 0 ? 0
            : Math.max(10, Math.min(64, (strip.width - 28 - spacing * (strip.cols.length - 1)) / strip.cols.length))
        Repeater {
            model: strip.cols
            delegate: Rectangle {
                required property var modelData
                readonly property var col: modelData
                width: row.w; height: 18
                color: col.focused ? Qt.rgba(strip.accent.r, strip.accent.g, strip.accent.b, 0.35) : "transparent"
                border { width: 1; color: col.focused ? strip.accent : Qt.rgba(strip.accent.r, strip.accent.g, strip.accent.b, 0.35) }
                Text {
                    anchors.centerIn: parent
                    width: parent.width - 6
                    visible: row.w >= 30
                    text: col.title.split(".").pop()
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                    color: col.focused ? Theme.fg : Theme.muted
                    font { family: Theme.mono; pixelSize: 10 }
                }
            }
        }
    }
    // 列が無いときの案内
    Text {
        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
        visible: strip.cols.length === 0
        text: "◀ COLUMNS ▶"
        color: Theme.faint
        font { family: Theme.mono; pixelSize: 11; letterSpacing: 1 }
    }
}
