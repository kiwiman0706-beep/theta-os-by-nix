import QtQuick
import Quickshell
import Quickshell.Io

// LiveUSB の「Theta OS をインストール」（theta-install）。Ubuntu のインストーラーのように、画面で順に選んで入れる。
//   ようこそ → ネットワーク → 機種 → ディスク → ユーザー → 確認 → インストール → 完了
// 実際に入れるのは scripts/install.sh（THETA_INSTALL_SCRIPT）。選んだ値を環境変数で、パスワードは標準入力で渡す。
// 試しの表示：THETA_INSTALL_DRYRUN=1（ディスクに触らない偽の進み方）、THETA_INSTALL_PAGE=<番号>（その画面から）
ShellRoot {
    id: root

    readonly property string script: Quickshell.env("THETA_INSTALL_SCRIPT") ?? ""
    readonly property string userName: Quickshell.env("THETA_INSTALL_USER") || "kiwi"
    readonly property bool dryrun: Quickshell.env("THETA_INSTALL_DRYRUN") === "1"
    readonly property var pages: ["ようこそ", "ネットワーク", "機種", "ディスク", "ユーザー", "確認", "インストール", "完了"]
    property int page: parseInt(Quickshell.env("THETA_INSTALL_PAGE") ?? "0") || 0

    // ── 選んだもの
    property string host: "theta-pc"
    property string hostGuess: "theta-pc"
    property var disk: null           // { path, size, model, tran, parts }
    property string password: ""
    property bool understood: false

    readonly property var hosts: [
        { id: "theta-pc", name: "ふつうの PC", note: "デスクトップ・ノート PC（x86_64）。迷ったらこれ" },
        { id: "theta-mba", name: "MacBook Air 2012", note: "Broadcom の無線 LAN・mbpfan・英数／かなキー" },
        { id: "theta-gpd", name: "GPD Pocket 2", note: "縦向きの画面を回す・倍率 1.5" },
        { id: "theta-vmware", name: "VMware の VM", note: "" },
        { id: "theta-vbox", name: "VirtualBox の VM", note: "" },
        { id: "theta-hyperv", name: "Hyper-V の VM", note: "" }
    ]

    function gb(b) { return b >= 1e12 ? (b / 1e12).toFixed(1) + " TB" : Math.round(b / 1e9) + " GB"; }
    function clean(s) { return s.replace(/\x1b\[[0-9;?]*[A-Za-z]/g, "").replace(/\r/g, ""); }

    // ── 機種の見当（VM の種類・DMI の名前）
    Process {
        running: true
        command: ["sh", "-c", "systemd-detect-virt 2>/dev/null; echo '|'; cat /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_name 2>/dev/null; ls /sys/class/drm 2>/dev/null | grep -q -- -DSI- && echo DSI-PANEL"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [virt, dmi] = text.split("|").map(x => x.trim());
                let h = "theta-pc";
                if (virt === "vmware") h = "theta-vmware";
                else if (virt === "oracle") h = "theta-vbox";
                else if (virt === "microsoft") h = "theta-hyperv";
                else if (/MacBookAir5,/.test(dmi)) h = "theta-mba";
                else if (/GPD/i.test(dmi) && /P2|Pocket ?2/i.test(dmi)) h = "theta-gpd";
                // Pocket 2 は DMI が「Default string」のことが多い。縦向きの DSI の画面がある小さな PC は Pocket 2 と見る
                else if (/DSI-PANEL/.test(dmi)) h = "theta-gpd";
                root.hostGuess = h;
                root.host = h;
            }
        }
    }

    // ── ネットワーク（nmcli）
    property string conn: "none"      // full / limited / portal / none
    property var wifis: []
    property string wifiMsg: ""
    property string joining: ""
    readonly property bool online: conn === "full" || dryrun
    Process {
        id: connCheck
        command: ["nmcli", "-t", "-f", "CONNECTIVITY", "general"]
        stdout: StdioCollector { onStreamFinished: root.conn = text.trim() || "none" }
    }
    Process {
        id: wifiScan
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "auto"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = {};
                const list = [];
                for (const line of text.split("\n")) {
                    // nmcli -t は値の中の : を \: にする
                    const f = line.replace(/\\:/g, "\u0001").split(":").map(x => x.replace(/\u0001/g, ":"));
                    if (f.length < 4 || !f[1] || seen[f[1]]) continue;
                    seen[f[1]] = true;
                    list.push({ ssid: f[1], signal: parseInt(f[2]) || 0, secure: f[3] !== "" && f[3] !== "--", active: f[0] === "*" });
                }
                list.sort((a, b) => (b.active - a.active) || (b.signal - a.signal));
                root.wifis = list.slice(0, 12);
            }
        }
    }
    Process {
        id: wifiJoin
        property string pw: ""
        stdinEnabled: true
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.wifiMsg = root.clean(text.trim()).split("\n").pop() }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.wifiMsg = root.clean(text.trim()).split("\n").pop() }
        onStarted: { write(pw + "\n"); pw = ""; }
        onExited: (code, status) => { root.joining = ""; if (code === 0) root.wifiMsg = "つながりました"; connCheck.running = true; wifiScan.running = true; }
    }
    function join(ssid, pw) {
        joining = ssid;
        wifiMsg = ssid + " につないでいます…";
        wifiJoin.pw = pw;
        wifiJoin.command = ["nmcli", "--ask", "dev", "wifi", "connect", ssid];
        wifiJoin.running = true;
    }
    Timer {
        interval: 3000; repeat: true; triggeredOnStart: true
        running: root.page === 1
        onTriggered: { if (!connCheck.running) connCheck.running = true; }
    }
    Timer {
        interval: 15000; repeat: true; triggeredOnStart: true
        running: root.page === 1
        onTriggered: { if (!wifiScan.running) wifiScan.running = true; }
    }

    // ── USB の追加パック・Wi-Fi の一覧（Ventoy の USB の theta-extras/・theta-wifi.txt。README「1 本の USB にまとめる」）
    readonly property string media: Quickshell.env("THETA_INSTALL_MEDIA") ?? ""
    property var extras: []          // [{ file, name, size, desc, on }]
    readonly property var extrasOn: extras.filter(e => e.on)
    Process {
        id: extrasScan
        running: root.media !== ""
        command: root.dryrun ? [root.media, "extras"] : ["sudo", "-n", root.media, "extras"] // 試しの表示では偽の手伝いを root なしで
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const l of text.split("\n")) {
                    const f = l.split("\t");
                    if (f.length >= 2 && f[0]) out.push({ file: f[0], name: f[1], size: f[2] ?? "", desc: f[3] ?? "", on: true });
                }
                root.extras = out;
            }
        }
    }
    function toggleExtra(i) { const e = extras.slice(); e[i] = Object.assign({}, e[i], { on: !e[i].on }); extras = e; }
    // theta-wifi.txt にある Wi-Fi が見えたら、1 回だけ自分でつなぐ
    property var wifiKnown: []       // [{ ssid, pw }]
    property bool wifiTried: false
    Process {
        id: wifiFile
        running: root.media !== ""
        command: root.dryrun ? [root.media, "wifi"] : ["sudo", "-n", root.media, "wifi"] // 試しの表示では偽の手伝いを root なしで
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const l of text.split("\n")) { const i = l.indexOf("\t"); if (i > 0) out.push({ ssid: l.slice(0, i), pw: l.slice(i + 1) }); }
                root.wifiKnown = out;
            }
        }
    }
    onWifisChanged: {
        if (wifiTried || online || joining !== "" || wifiKnown.length === 0) return;
        const k = wifiKnown.find(w => wifis.some(n => n.ssid === w.ssid));
        if (k) { wifiTried = true; join(k.ssid, k.pw); }
    }

    // ── ディスク（起動に使っている USB メモリ・CD・メモリの上のディスクは出さない）
    property var disks: []
    Process {
        id: diskScan
        running: true
        command: ["sh", "-c", "s=$(findmnt -no SOURCE /iso 2>/dev/null); [ -n \"$s\" ] && lsblk -no PKNAME \"$s\" | head -n1; echo '|'; lsblk -J -b -o NAME,PATH,SIZE,MODEL,TYPE,RM,TRAN,FSTYPE,LABEL"]
        stdout: StdioCollector {
            onStreamFinished: {
                const i = text.indexOf("|");
                const live = text.slice(0, i).trim();
                let j = {};
                try { j = JSON.parse(text.slice(i + 1)); } catch (e) {}
                const out = [];
                for (const d of (j.blockdevices ?? [])) {
                    if (d.type !== "disk" || /^(loop|zram|sr|ram)/.test(d.name) || /^mmcblk\d+(boot|rpmb)/.test(d.name)) continue;
                    if (d.name === live || Number(d.size) < 4e9) continue;
                    // 起動に使っている Ventoy の USB は出さない（Ventoy から起動すると /iso の元が Ventoy の仕組みの中になり、上の live では見分けられない）
                    if ((d.children ?? []).some(c => c.label === "Ventoy" || c.label === "VTOYEFI")) continue;
                    const parts = (d.children ?? []).map(c => [c.label, c.fstype].filter(x => x).join(" ")).filter(x => x);
                    out.push({ path: d.path, size: Number(d.size), model: (d.model ?? "").trim() || d.name, tran: d.tran ?? "", removable: d.rm === true || d.rm === "1", parts: parts });
                }
                out.sort((a, b) => (a.removable - b.removable));
                root.disks = out;
                // 初めは、取り外せない 20 GB 以上のディスクのうち最初のもの
                if (!root.disk && out.length) root.disk = out.find(d => !d.removable && d.size >= 20e9) ?? out[0];
            }
        }
    }

    // ── インストール
    readonly property var steps: [
        { key: "ネットワークを確認", label: "ネットワークを確かめる" },
        { key: "パーティションを作る", label: "ディスクを消して区切る" },
        { key: "ハードウェア設定", label: "この PC の部品を調べ、設定を取ってくる" },
        { key: "インストール", label: "Theta OS を入れる（いちばん長い）" },
        { key: "設定一式", label: "設定一式をホームに置く" },
        { key: "パスワード", label: "パスワードを付ける" },
        { key: "追加のアプリ", label: "USB の追加のアプリを入れる" }
    ]
    property int step: -1
    property var log: []
    property int fetchTotal: 0
    property int fetchDone: 0
    property bool failed: false
    property bool finished: false
    property string error: ""

    Process {
        id: installer
        stdinEnabled: true
        stdout: SplitParser { onRead: line => root.onLine(line) }
        onStarted: write(root.password + "\n")
        onExited: (code, status) => {
            if (code === 0) { root.finished = true; root.page = 7; }
            else { root.failed = true; if (!root.error) root.error = "途中で止まりました（" + code + "）"; }
        }
    }
    function onLine(raw) {
        const line = clean(raw);
        if (line.trim() === "") return;
        const say = line.match(/^== (.*)/);
        if (say) {
            const k = steps.findIndex(s => say[1].startsWith(s.key));
            if (k >= 0) step = k;
        }
        const err = line.match(/^!! (.*)/);
        if (err) error = err[1];
        const many = line.match(/these (\d+) paths will be fetched/);
        if (many) fetchTotal += parseInt(many[1]);
        else if (/this path will be fetched/.test(line)) fetchTotal += 1;
        if (/^copying path /.test(line)) fetchDone += 1;
        const l = log.concat([line.length > 160 ? line.slice(0, 160) + "…" : line]);
        log = l.slice(-7);
    }
    function startInstall() {
        page = 6; step = -1; log = []; fetchTotal = 0; fetchDone = 0; failed = false; error = "";
        const fake = "for s in 'ネットワークを確認' 'パーティションを作る' 'ハードウェア設定を作り' 'インストール（試し）'; do echo \"== $s\"; sleep 1.5; done;"
            + " echo 'these 40 paths will be fetched (120 MiB download)'; i=0; while [ $i -lt 40 ]; do echo \"copying path '/nix/store/xxxx-pkg-$i' from 'https://cache.nixos.org'...\"; i=$((i+1)); sleep 0.15; done;"
            + " echo '== 設定一式を置く'; sleep 1; read -r pw; echo '== パスワードを付ける'; sleep 1; echo '== 完了'";
        installer.command = dryrun
            ? ["sh", "-c", fake]
            : ["bash", "-c", "set -o pipefail; { sudo -n env PATH=\"$PATH\" \"$@\" sh \"$THETA_INSTALL_SCRIPT\" && if [ -n \"$EXTRAS\" ]; then echo '== 追加のアプリ'; printf '%s\\n' \"$EXTRAS\" | xargs -d '\\n' sudo -n \"$THETA_INSTALL_MEDIA\" apply \"/mnt/home/$THETA_INSTALL_USER\"; fi; } 2>&1 | tee /tmp/theta-install.log", "theta-install",
               "THETA_HOST=" + host, "THETA_DISK=" + disk.path, "THETA_USER=" + userName,
               "THETA_FORCE=1", "THETA_YES=1", "THETA_NO_POWEROFF=1", "THETA_PASSWORD_STDIN=1"];
        installer.environment = { EXTRAS: extrasOn.map(e => e.file).join("\n") };
        installer.running = true;
    }

    function next() {
        if (page === 0) page = 1;
        else if (page === 1 && online) page = 2;
        else if (page === 2) { page = 3; diskScan.running = true; }
        else if (page === 3 && disk) page = 4;
        else if (page === 4 && pwOk) { password = pw1.text; page = 5; }
        else if (page === 5 && understood) startInstall();
    }
    Component.onCompleted: if (dryrun && page === 6) { password = "x"; startInstall(); }
    function back() { if (page > 0 && page < 6) page -= 1; }
    readonly property bool pwOk: pw1.text.length >= 4 && pw1.text === pw2.text

    // ── 部品
    component Btn: Item {
        id: b
        property string text
        property bool primary: false
        property bool danger: false
        property bool enabled: true
        signal clicked()
        implicitWidth: Math.max(140, lbl.implicitWidth + 48); implicitHeight: 44
        opacity: enabled ? 1 : 0.35
        Chamfer {
            anchors.fill: parent; cut: 9
            stroke: b.danger ? "#E5484D" : Theme.accent
            fill: b.primary ? (b.danger ? (ma.containsMouse ? "#C9373C" : "#A82C30") : (ma.containsMouse ? Qt.lighter(Theme.accent, 1.12) : Theme.accent))
                            : (ma.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent")
        }
        Text {
            id: lbl; anchors.centerIn: parent; text: b.text
            color: b.primary ? (b.danger ? "#FFFFFF" : Theme.onAccent) : Theme.accent
            font { family: Theme.ui; pixelSize: 15; bold: true; letterSpacing: 1 }
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: b.enabled; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }
    component Choice: Item {
        id: c
        property bool selected: false
        property string title
        property string note
        property string tag
        signal clicked()
        width: parent ? parent.width : 400; height: note ? 62 : 46
        Chamfer {
            anchors.fill: parent; cut: 8
            stroke: c.selected ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, cm.containsMouse ? 0.6 : 0.25)
            strokeWidth: c.selected ? 2 : 1
            fill: c.selected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent"
        }
        Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; rotation: 45; color: c.selected ? Theme.accent : "transparent"; border.color: Theme.accent; border.width: 1 }
        Column {
            x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 56 - tagT.width
            Text { text: c.title; color: Theme.fg; elide: Text.ElideRight; width: parent.width; font { family: Theme.ui; pixelSize: 15; bold: c.selected } }
            Text { visible: c.note !== ""; text: c.note; color: Theme.muted; elide: Text.ElideRight; width: parent.width; font { family: Theme.ui; pixelSize: 12 } }
        }
        Text { id: tagT; anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } text: c.tag; color: Theme.accent; font { family: Theme.mono; pixelSize: 12; letterSpacing: 1 } }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: c.clicked() }
    }
    component Field: Item {
        id: fl
        property alias text: inp.text
        property alias input: inp
        property string label
        property bool secret: false
        width: 360; height: 64
        Text { text: fl.label; color: Theme.muted; font { family: Theme.ui; pixelSize: 12 } }
        Chamfer { y: 20; width: parent.width; height: 42; cut: 8; stroke: inp.activeFocus ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35); fill: Qt.rgba(0, 0, 0, 0.25) }
        TextInput {
            id: inp; x: 14; y: 20; width: parent.width - 28; height: 42
            verticalAlignment: TextInput.AlignVCenter; clip: true
            echoMode: fl.secret ? TextInput.Password : TextInput.Normal
            color: Theme.fg; selectionColor: Theme.accent; selectedTextColor: Theme.onAccent
            font { family: Theme.mono; pixelSize: 17 }
            onAccepted: root.next()
        }
    }
    component H: Text { color: Theme.fg; font { family: Theme.ui; pixelSize: 26; bold: true } }
    component P: Text { color: Theme.muted; wrapMode: Text.WordWrap; lineHeight: 1.3; font { family: Theme.ui; pixelSize: 14 } }

    FloatingWindow {
        id: win
        title: "Theta OS をインストール"
        implicitWidth: 1040; implicitHeight: 680
        color: Theme.bg

        // 地：紺の地に、金の細い枠と角の切れた二重線
        Rectangle { anchors.fill: parent; gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(Theme.bg, 1.25) }
            GradientStop { position: 1; color: Theme.bg } } }
        Chamfer { anchors.fill: parent; anchors.margins: 10; cut: 18; double: true; strokeWidth: 1 }

        // ── 左：進み具合
        Item {
            id: side
            x: 34; y: 34; width: 236; height: parent.height - 68
            Image {
                id: seal; width: 72; height: 72; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true
                source: Quickshell.env("THETA_INSTALL_SEAL") ? "file://" + Quickshell.env("THETA_INSTALL_SEAL") : ""
                visible: status === Image.Ready
            }
            Column {
                y: seal.visible ? 84 : 0; spacing: 2
                Text { text: "THETA OS"; color: Theme.accent; font { family: Theme.display; pixelSize: 26; letterSpacing: 4 } }
                Text { text: "INSTALL SEQUENCE"; color: Theme.muted; font { family: Theme.mono; pixelSize: 12; letterSpacing: 3 } }
            }
            Column {
                y: seal.visible ? 170 : 86; width: parent.width; spacing: 6
                Repeater {
                    model: root.pages
                    delegate: Item {
                        required property string modelData
                        required property int index
                        readonly property bool cur: index === root.page
                        readonly property bool done: index < root.page
                        width: parent.width; height: 34
                        Rectangle { visible: cur; anchors.fill: parent; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.1) }
                        Rectangle { visible: cur; width: 3; height: parent.height; color: Theme.accent }
                        Text { x: 14; anchors.verticalCenter: parent.verticalCenter; text: ("0" + (index + 1)).slice(-2); color: cur || done ? Theme.accent : Theme.faint; font { family: Theme.mono; pixelSize: 13 } }
                        Text { x: 44; anchors.verticalCenter: parent.verticalCenter; text: modelData; color: cur ? Theme.fg : done ? Theme.muted : Theme.faint; font { family: Theme.ui; pixelSize: 14; bold: cur } }
                        Text { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } visible: done; text: "✓"; color: Theme.accent; font.pixelSize: 13 }
                    }
                }
            }
            Text {
                anchors.bottom: parent.bottom; width: parent.width; wrapMode: Text.WordWrap
                text: root.dryrun ? "試しの表示（ディスクには触りません）" : "LiveUSB：試した変更は電源を切ると消えます"
                color: root.dryrun ? Theme.accent : Theme.faint; font { family: Theme.ui; pixelSize: 11 }
            }
        }
        Rectangle { x: 296; y: 34; width: 1; height: parent.height - 68; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }

        // ── 右：中身
        Item {
            id: body
            x: 330; y: 44; width: parent.width - 330 - 44; height: parent.height - 44 - 110

            // 0 ようこそ
            Column {
                visible: root.page === 0; width: parent.width; spacing: 18
                H { text: "Theta OS へようこそ" }
                P { width: parent.width; text: "いま USB メモリから動いています。この PC の中身には、まだ何も触っていません。\nこのまま試すことも、この PC に入れることもできます。" }
                Item { width: 1; height: 20 }
                Row {
                    spacing: 18
                    Repeater {
                        model: [
                            { t: "試してみる", d: "このまま使う。電源を切ると元に戻る", i: 0 },
                            { t: "この PC にインストール", d: "選んだディスクを消して Theta OS を入れる", i: 1 }
                        ]
                        delegate: Item {
                            id: card
                            required property var modelData
                            width: (body.width - 18) / 2; height: 170
                            Chamfer {
                                anchors.fill: parent; cut: 14; double: card.modelData.i === 1
                                stroke: Theme.accent; strokeWidth: wm.containsMouse ? 2 : 1
                                fill: card.modelData.i === 1 ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, wm.containsMouse ? 0.2 : 0.1) : (wm.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent")
                            }
                            Column {
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 26 }
                                spacing: 10
                                Text { text: card.modelData.i === 1 ? "⬇" : "▶"; color: Theme.accent; font.pixelSize: 30 }
                                Text { text: card.modelData.t; color: Theme.fg; font { family: Theme.ui; pixelSize: 19; bold: true } }
                                Text { text: card.modelData.d; color: Theme.muted; width: parent.width; wrapMode: Text.WordWrap; font { family: Theme.ui; pixelSize: 13 } }
                            }
                            MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: card.modelData.i === 1 ? root.next() : Qt.quit() }
                        }
                    }
                }
                P { width: parent.width; font.pixelSize: 12; color: Theme.faint
                    text: "あとで入れるときは、START の「Theta OS をインストール」から開けます。" }
            }

            // 1 ネットワーク
            Column {
                visible: root.page === 1; width: parent.width; spacing: 14
                H { text: "ネットワーク" }
                P { width: parent.width; text: "入れるときにインターネットから部品を取ってきます（数 GB）。有線ならつなぐだけ、無線 LAN は下から選びます。" }
                Row {
                    spacing: 10
                    Rectangle { width: 10; height: 10; radius: 5; anchors.verticalCenter: parent.verticalCenter; color: root.online ? "#3FB950" : root.conn === "none" ? "#E5484D" : "#D29922" }
                    Text { color: Theme.fg; font { family: Theme.ui; pixelSize: 14 }
                        text: root.online ? "インターネットにつながっています" : root.conn === "none" ? "つながっていません" : "つながっていますが、インターネットに出られません（" + root.conn + "）" }
                }
                Item {
                    width: parent.width; height: 300
                    ListView {
                        id: wl; anchors.fill: parent; clip: true; spacing: 6
                        model: root.wifis
                        property string open: ""
                        delegate: Column {
                            required property var modelData
                            width: wl.width; spacing: 6
                            Choice {
                                width: wl.width
                                title: modelData.ssid + (modelData.active ? "（接続中）" : "")
                                selected: modelData.active
                                tag: (modelData.secure ? "🔒 " : "") + "▂▄▆█".slice(0, Math.max(1, Math.ceil(modelData.signal / 25)))
                                onClicked: {
                                    if (modelData.active) return;
                                    if (modelData.secure) { wl.open = wl.open === modelData.ssid ? "" : modelData.ssid; }
                                    else root.join(modelData.ssid, "");
                                }
                            }
                            Row {
                                visible: wl.open === modelData.ssid; spacing: 12; leftPadding: 40
                                Field { id: wpw; label: "パスワード"; secret: true; width: 300
                                    input.onAccepted: { root.join(modelData.ssid, wpw.text); wpw.text = ""; wl.open = ""; } }
                                Btn { y: 20; text: "つなぐ"; primary: true; enabled: root.joining === ""
                                    onClicked: { root.join(modelData.ssid, wpw.text); wpw.text = ""; wl.open = ""; } }
                            }
                        }
                    }
                    P { anchors.centerIn: parent; visible: root.wifis.length === 0; text: "無線 LAN を探しています…（有線なら、ケーブルをつなぐだけ）" }
                }
                Row {
                    spacing: 16
                    Text { text: root.wifiMsg; color: Theme.accent; font { family: Theme.ui; pixelSize: 13 } anchors.verticalCenter: parent.verticalCenter }
                }
            }

            // 2 機種
            Column {
                visible: root.page === 2; width: parent.width; spacing: 12
                H { text: "この PC の機種" }
                P { width: parent.width; text: "機種に合わせた設定で入れます。見当をつけて選んであります（「この PC らしい」）。" }
                Repeater {
                    model: root.hosts
                    delegate: Choice {
                        required property var modelData
                        width: body.width
                        title: modelData.name; note: modelData.note
                        tag: modelData.id === root.hostGuess ? "この PC らしい" : ""
                        selected: root.host === modelData.id
                        onClicked: root.host = modelData.id
                    }
                }
            }

            // 3 ディスク
            Column {
                visible: root.page === 3; width: parent.width; spacing: 12
                H { text: "入れる先のディスク" }
                P { width: parent.width; text: "選んだディスクは、中身がすべて消えます（Windows などと並べて入れることはできません）。起動に使っている USB メモリは出していません。" }
                ListView {
                    width: parent.width; height: Math.min(contentHeight, 300); clip: true; spacing: 8
                    model: root.disks
                    delegate: Choice {
                        required property var modelData
                        width: body.width
                        title: modelData.model + "　" + root.gb(modelData.size) + (modelData.removable ? "　（取り外せるディスク）" : "")
                        note: modelData.path + "　" + (modelData.tran ? modelData.tran.toUpperCase() + "　" : "")
                              + (modelData.parts.length ? "今の中身：" + modelData.parts.join("・") : "空のディスク")
                        tag: modelData.size < 32e9 ? "小さすぎるかも" : ""
                        selected: root.disk?.path === modelData.path
                        onClicked: root.disk = modelData
                    }
                }
                P { visible: root.disks.length === 0; text: "入れられるディスクが見つかりません。" }
                Btn { text: "探し直す"; onClicked: diskScan.running = true }
            }

            // 4 ユーザー
            Column {
                visible: root.page === 4; width: parent.width; spacing: 14
                H { text: "ユーザー" }
                P { width: parent.width; text: "入れた後にログインするときのパスワードを決めます。ユーザー名は " + root.userName + " です（設定の flake.nix で変えられます）。" }
                Field { id: pw1; label: "パスワード（4 文字以上）"; secret: true }
                Field { id: pw2; label: "もう一度"; secret: true }
                Text {
                    color: root.pwOk ? Theme.accent : "#E5484D"; font { family: Theme.ui; pixelSize: 13 }
                    text: pw1.text === "" ? "" : pw1.text.length < 4 ? "4 文字以上にしてください" : pw1.text !== pw2.text ? "2 つが同じではありません" : "✓"
                }
                onVisibleChanged: if (visible) pw1.input.forceActiveFocus()
            }

            // 5 確認
            Column {
                visible: root.page === 5; width: parent.width; spacing: 14
                H { text: "確認" }
                Grid {
                    columns: 2; columnSpacing: 24; rowSpacing: 10
                    Repeater {
                        model: [
                            "機種", (root.hosts.find(h => h.id === root.host)?.name ?? root.host) + "（" + root.host + "）",
                            "ディスク", root.disk ? root.disk.model + "　" + root.gb(root.disk.size) + "　" + root.disk.path : "",
                            "ユーザー", root.userName,
                            "かかる時間", "30 分〜1 時間ほど（回線しだい）"
                        ]
                        delegate: Text {
                            required property string modelData
                            required property int index
                            text: modelData
                            color: index % 2 ? Theme.fg : Theme.muted
                            font { family: Theme.ui; pixelSize: 15; bold: index % 2 === 1 }
                        }
                    }
                }
                // USB の追加のアプリ（Office など）。印を付けたものを、入れ終わったあとホームに入れる
                Column {
                    visible: root.extras.length > 0
                    width: parent.width; spacing: 6
                    Text { text: "USB の追加のアプリ（押すと印の付け外し）"; color: Theme.muted; font { family: Theme.ui; pixelSize: 14 } }
                    Repeater {
                        model: root.extras
                        delegate: Item {
                            required property var modelData
                            required property int index
                            width: parent.width; height: 28
                            Rectangle { width: 20; height: 20; anchors.verticalCenter: parent.verticalCenter; color: modelData.on ? Theme.accent : "transparent"; border.color: Theme.accent
                                Text { anchors.centerIn: parent; text: "✓"; visible: modelData.on; color: Theme.onAccent; font.pixelSize: 14 } }
                            Text { x: 32; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 32; elide: Text.ElideRight
                                text: modelData.name + "　" + modelData.size + (modelData.desc ? "　" + modelData.desc : "")
                                color: Theme.fg; font { family: Theme.ui; pixelSize: 14 } }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleExtra(index) }
                        }
                    }
                }
                Item { width: 1; height: 6 }
                Item {
                    width: parent.width; height: 74
                    Chamfer { anchors.fill: parent; cut: 10; stroke: "#E5484D"; fill: Qt.rgba(0.9, 0.28, 0.3, 0.1) }
                    Text { x: 18; anchors.verticalCenter: parent.verticalCenter; text: "⚠"; color: "#E5484D"; font.pixelSize: 26 }
                    P { x: 58; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 76; color: Theme.fg
                        text: (root.disk ? root.disk.path : "") + " の中身は、すべて消えて元に戻せません。"
                              + (root.disk && root.disk.parts.length ? "今あるもの：" + root.disk.parts.join("・") : "") }
                }
                Item {
                    width: parent.width; height: 30
                    Rectangle { width: 20; height: 20; anchors.verticalCenter: parent.verticalCenter; color: root.understood ? Theme.accent : "transparent"; border.color: Theme.accent
                        Text { anchors.centerIn: parent; text: "✓"; visible: root.understood; color: Theme.onAccent; font.pixelSize: 14 } }
                    Text { x: 32; anchors.verticalCenter: parent.verticalCenter; text: "消えてよいことを確かめました"; color: Theme.fg; font { family: Theme.ui; pixelSize: 14 } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.understood = !root.understood }
                }
            }

            // 6 インストール
            Column {
                visible: root.page === 6; width: parent.width; spacing: 12
                H { text: root.failed ? "インストールが止まりました" : "インストールしています" }
                P { width: parent.width; text: root.failed ? root.error : "終わるまで電源を切らず、USB メモリを抜かないでください。この間も、ほかのアプリは使えます。" ; color: root.failed ? "#E5484D" : Theme.muted }
                Column {
                    spacing: 7
                    Repeater {
                        model: root.extrasOn.length ? root.steps : root.steps.slice(0, -1)
                        delegate: Row {
                            required property var modelData
                            required property int index
                            spacing: 12
                            readonly property bool cur: index === root.step && !root.finished
                            readonly property bool done: index < root.step || root.finished
                            Text { width: 20; text: done ? "✓" : cur ? (root.failed ? "✕" : "▶") : "·"; color: cur && root.failed ? "#E5484D" : done || cur ? Theme.accent : Theme.faint; font.pixelSize: 15
                                SequentialAnimation on opacity { running: cur && !root.failed; loops: Animation.Infinite
                                    NumberAnimation { to: 0.3; duration: 600 } NumberAnimation { to: 1; duration: 600 } } }
                            Text { text: modelData.label; color: cur ? Theme.fg : done ? Theme.muted : Theme.faint; font { family: Theme.ui; pixelSize: 14; bold: cur } }
                            Text { visible: index === 3 && root.fetchTotal > 0 && (cur || done); color: Theme.accent; font { family: Theme.mono; pixelSize: 13 }
                                text: Math.min(root.fetchDone, root.fetchTotal) + " / " + root.fetchTotal }
                        }
                    }
                }
                // 進み具合の帯：部品の数が分かれば割合、分からなければ流れる光
                Item {
                    width: parent.width; height: 8; clip: true
                    readonly property real frac: root.fetchTotal > 0 && root.step === 3 ? Math.min(1, root.fetchDone / root.fetchTotal) : -1
                    Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15) }
                    Rectangle {
                        visible: parent.frac >= 0; height: parent.height; color: Theme.accent
                        width: parent.width * Math.max(0, parent.frac)
                        Behavior on width { NumberAnimation { duration: 300 } }
                    }
                    Rectangle {
                        id: runner; visible: parent.frac < 0 && !root.failed; width: parent.width * 0.25; height: parent.height
                        gradient: Gradient { orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.5; color: Theme.accent } GradientStop { position: 1; color: "transparent" } }
                        NumberAnimation on x { from: -runner.width; to: body.width; duration: 1600; loops: Animation.Infinite; running: runner.visible }
                    }
                }
                Item {
                    width: parent.width; height: 150
                    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.3); border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2) }
                    Column {
                        x: 12; y: 10; width: parent.width - 24
                        Repeater {
                            model: root.log
                            delegate: Text { required property string modelData; width: parent.width; elide: Text.ElideRight; text: modelData; color: Theme.muted; font { family: Theme.mono; pixelSize: 11 } }
                        }
                    }
                }
                P { visible: root.failed; width: parent.width; font.pixelSize: 12
                    text: "くわしい記録：/tmp/theta-install.log。ネットが切れたなどなら「もう一度」で、初めからやり直せます。" }
            }

            // 7 完了
            Column {
                visible: root.page === 7; width: parent.width; spacing: 18
                H { text: "インストールできました" }
                P { width: parent.width; text: "再起動すると、入れた Theta OS が起動します。\n画面が暗くなったら USB メモリを抜いてください（抜かないと、また LiveUSB が起動することがあります）。\nログイン：ユーザー " + root.userName + "・決めたパスワード" }
                Item {
                    width: 160; height: 160
                    Chamfer { anchors.fill: parent; cut: 20; double: true }
                    Text { anchors.centerIn: parent; text: "✓"; color: Theme.accent; font.pixelSize: 80 }
                }
            }
        }

        // ── 下：ボタン
        Row {
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: 44; bottomMargin: 40 }
            spacing: 14
            Btn { visible: root.page > 0 && root.page < 6; text: "戻る"; onClicked: root.back() }
            Btn { visible: root.page === 1; text: "ネットワークの設定"; onClicked: Quickshell.execDetached(["nm-connection-editor"]) }
            Btn {
                visible: root.page >= 1 && root.page <= 4
                text: root.page === 1 && !root.online ? "つながるのを待っています" : "次へ"
                primary: true
                enabled: (root.page === 1 && root.online) || root.page === 2 || (root.page === 3 && root.disk !== null) || (root.page === 4 && root.pwOk)
                onClicked: root.next()
            }
            Btn { visible: root.page === 5; text: "消してインストール"; primary: true; danger: true; enabled: root.understood; onClicked: root.next() }
            Btn { visible: root.page === 6 && root.failed; text: "もう一度"; primary: true; onClicked: root.startInstall() }
            Btn { visible: root.page === 6 && root.failed; text: "閉じる"; onClicked: Qt.quit() }
            Btn { visible: root.page === 7; text: "このまま試す"; onClicked: Qt.quit() }
            Btn { visible: root.page === 7; text: "再起動"; primary: true; onClicked: Quickshell.execDetached(["systemctl", "reboot"]) }
        }
        Shortcut { sequence: "Escape"; enabled: root.page < 6 || root.failed || root.finished; onActivated: root.page === 0 || root.page >= 6 ? Qt.quit() : root.back() }
    }
}
