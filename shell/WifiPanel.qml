import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// 無線 LAN を一覧から選んでつなぐ（右上に出る。どのテーマでも）
//   ・開き方：右上の状態の NETWORK・Wi-Fi のボタン、または theta-theme wifi
//   ・鍵のかかった網は、押すとパスワードの欄が出る。前につないだ網は、そのままつなぐ
//   ・パスワードは nmcli に標準入力で渡す（コマンドの引数・記録には残さない）。覚えるのは NetworkManager
PanelWindow {
    id: win
    readonly property string screenName: screen?.name ?? ""
    readonly property bool shown: Ui.open === "wifi" && (Ui.screenName === "" || Ui.screenName === screenName)
    visible: shown
    anchors { top: true; right: true }
    margins { top: Ui.band + 6; right: 52 } // 右のタブの列を避ける
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 400
    implicitHeight: body.implicitHeight + 32
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "theta-wifi"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property var nets: []        // [{ ssid, signal, secure, active, saved }]
    property var saved: ({})     // つないだことのある網の名前
    property string openSsid: "" // パスワードの欄を出している網
    property string joining: ""
    property string msg: ""
    property bool radioOn: true

    function clean(s) { return s.replace(/\x1b\[[0-9;]*m/g, ""); }
    function split(line) { return line.replace(/\\:/g, "\u0001").split(":").map(x => x.replace(/\u0001/g, ":")); }

    onShownChanged: if (shown) { msg = ""; openSsid = ""; refresh(true); }

    function refresh(rescan) {
        if (!radio.running) radio.running = true;
        if (!savedList.running) savedList.running = true;
        scan.command = ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", rescan ? "yes" : "auto"];
        if (!scan.running) scan.running = true;
    }
    Timer { interval: 8000; repeat: true; running: win.shown; onTriggered: win.refresh(false) }

    Process {
        id: radio
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector { onStreamFinished: win.radioOn = text.trim() === "enabled" }
    }
    Process {
        id: savedList
        command: ["nmcli", "-t", "-f", "NAME,TYPE", "con", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = {};
                for (const l of text.split("\n")) { const f = win.split(l); if (f.length >= 2 && f[1].indexOf("wireless") >= 0) s[f[0]] = true; }
                win.saved = s;
            }
        }
    }
    Process {
        id: scan
        stdout: StdioCollector {
            onStreamFinished: {
                // 同じ名前の電波（中継器・2.4/5 GHz）は 1 行にまとめる。どれかにつながっていれば「接続中」
                const seen = {}, list = [];
                for (const line of text.split("\n")) {
                    const f = win.split(line);
                    if (f.length < 4 || !f[1]) continue;
                    const n = { ssid: f[1], signal: parseInt(f[2]) || 0, secure: f[3] !== "" && f[3] !== "--", active: f[0] === "*" };
                    const o = seen[n.ssid];
                    if (o) { o.active = o.active || n.active; o.signal = Math.max(o.signal, n.signal); continue; }
                    seen[n.ssid] = n;
                    list.push(n);
                }
                list.sort((a, b) => (b.active - a.active) || (b.signal - a.signal));
                win.nets = list.slice(0, 14);
            }
        }
    }
    Process {
        id: join
        property string pw: ""
        property string ssid: ""
        stdinEnabled: true
        stdout: StdioCollector { id: joinOut }
        stderr: StdioCollector { id: joinErr }
        onStarted: { write(pw + "\n"); pw = ""; }
        onExited: (code, status) => {
            win.joining = "";
            if (code === 0) { win.msg = ssid + " につながりました"; win.openSsid = ""; }
            else {
                const t = win.clean((joinErr.text || joinOut.text || "").trim()).split("\n").pop();
                win.msg = "つながりませんでした" + (t ? "：" + t : "");
                win.openSsid = ssid; // パスワードが違うときは、もう一度入れられるように
            }
            win.refresh(false);
        }
    }
    function connect(ssid, pw) {
        joining = ssid; msg = ssid + " につないでいます…";
        join.ssid = ssid; join.pw = pw;
        join.command = ["nmcli", "--ask", "dev", "wifi", "connect", ssid];
        join.running = true;
    }
    function pick(n) {
        if (n.active || joining !== "") return;
        if (!n.secure || saved[n.ssid]) connect(n.ssid, "");
        else { openSsid = openSsid === n.ssid ? "" : n.ssid; msg = ""; }
    }

    component Btn: MouseArea {
        id: b
        property string label
        width: t.implicitWidth + 24; height: 28
        hoverEnabled: true
        Chamfer { anchors.fill: parent; cut: 6; strokeWidth: 1
            stroke: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, b.containsMouse ? 0.9 : 0.45)
            fill: b.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent" }
        Text { id: t; anchors.centerIn: parent; text: b.label; color: Theme.fg; font { family: Theme.mono; pixelSize: 11; letterSpacing: 1 } }
    }

    Chamfer { anchors.fill: parent; cut: 14; double: true; fill: Qt.rgba(0.01, 0.025, 0.06, 0.95) } // ぼかしの無い Niri でも読めるよう濃く

    Column {
        id: body
        x: 18; y: 16
        width: parent.width - 36
        spacing: 8

        Item {
            width: parent.width; height: 26
            Text { text: "WI-FI"; color: Theme.accent; font { family: Theme.display; pixelSize: 16; letterSpacing: 2 } anchors.verticalCenter: parent.verticalCenter }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 6
                Btn { label: "再検索"; visible: win.radioOn; onClicked: win.refresh(true) }
                Btn { label: win.radioOn ? "OFF" : "ON"
                    onClicked: { Quickshell.execDetached(["nmcli", "radio", "wifi", win.radioOn ? "off" : "on"]); radioLater.start(); } }
                Btn { label: "×"; onClicked: Ui.close() }
            }
            Timer { id: radioLater; interval: 1500; onTriggered: win.refresh(true) }
        }
        Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }

        Text {
            visible: !win.radioOn || win.nets.length === 0
            text: !win.radioOn ? "無線 LAN は切ってあります（ON で入れる）" : "探しています…"
            color: Theme.muted; font { family: Theme.ui; pixelSize: 13 }
        }

        Repeater {
            model: win.radioOn ? win.nets : []
            delegate: Column {
                id: row
                required property var modelData
                width: body.width
                spacing: 6
                MouseArea {
                    id: hit
                    width: parent.width; height: 34
                    hoverEnabled: true
                    onClicked: win.pick(row.modelData)
                    Rectangle {
                        anchors.fill: parent
                        color: row.modelData.active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                             : hit.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08) : "transparent"
                        border { width: row.modelData.active ? 1 : 0; color: Theme.accent }
                    }
                    // 電波の強さ（4 本の棒）
                    Row {
                        id: bars
                        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                width: 3; height: 4 + index * 3
                                anchors.bottom: parent.bottom
                                color: row.modelData.signal > index * 25 ? Theme.accent : Qt.rgba(1, 1, 1, 0.15)
                            }
                        }
                    }
                    Text {
                        anchors { left: bars.right; leftMargin: 12; right: tag.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: row.modelData.ssid
                        elide: Text.ElideRight
                        color: Theme.fg; font { family: Theme.ui; pixelSize: 14 }
                    }
                    Text {
                        id: tag
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        text: win.joining === row.modelData.ssid ? "…"
                            : row.modelData.active ? "接続中"
                            : (win.saved[row.modelData.ssid] ? "保存済み " : "") + (row.modelData.secure ? "󰌾" : "")
                        color: row.modelData.active ? Theme.accent : Theme.muted
                        font { family: "JetBrainsMono Nerd Font"; pixelSize: 12 }
                    }
                }
                // パスワードの欄
                Row {
                    visible: win.openSsid === row.modelData.ssid
                    spacing: 8
                    leftPadding: 10
                    onVisibleChanged: if (visible) { pw.text = ""; pw.forceActiveFocus(); }
                    Rectangle {
                        width: body.width - 100; height: 30
                        color: Qt.rgba(0, 0, 0, 0.35)
                        border { width: 1; color: pw.activeFocus ? Theme.accent : Qt.rgba(1, 1, 1, 0.2) }
                        TextInput {
                            id: pw
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: show.checked ? TextInput.Normal : TextInput.Password
                            color: Theme.fg; font { family: Theme.mono; pixelSize: 13 }
                            clip: true
                            onAccepted: if (text !== "") { win.connect(row.modelData.ssid, text); text = ""; }
                            Keys.onEscapePressed: win.openSsid = ""
                            Text { anchors.verticalCenter: parent.verticalCenter; visible: pw.text === ""; text: "パスワード"; color: Theme.faint; font: pw.font }
                        }
                        MouseArea {
                            id: show
                            property bool checked: false
                            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                            width: 28
                            onClicked: show.checked = !show.checked
                            Text { anchors.centerIn: parent; text: show.checked ? "󰈈" : "󰈉"; color: Theme.muted; font { family: "JetBrainsMono Nerd Font"; pixelSize: 13 } }
                        }
                    }
                    Btn { label: "つなぐ"; onClicked: if (pw.text !== "") { win.connect(row.modelData.ssid, pw.text); pw.text = ""; } }
                }
            }
        }

        Text {
            visible: win.msg !== ""
            width: parent.width
            wrapMode: Text.Wrap
            text: win.msg
            color: Theme.accent; font { family: Theme.ui; pixelSize: 12 }
        }
        Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }
        Row {
            spacing: 8
            Btn { label: "詳しい設定"; onClicked: Ui.run(["nm-connection-editor"]) }
            Btn { label: "隠れた網につなぐ"; onClicked: Ui.run(["nm-connection-editor", "--create", "--type=wifi"]) }
        }
    }
}
