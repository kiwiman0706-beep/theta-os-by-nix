import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

// Theta OS のログイン画面（greetd + cage の中で動く）。
// 今のテーマ（theta-theme が /var/lib/theta/greeter に置く shell.json と壁紙）で描く。
//   agency（SECURED）… 起動の画面の続き（BootScene）。紋章の下に名前とパスワードの欄
//   gazee            … 立体の窓に黄色い札「ログイン」
//   hud（DARK・LIGHT）… 計器盤の細い線
ShellRoot {
    id: root

    property string user: Theme.t.user ?? "kiwi"
    property string message: ""
    property bool busy: false
    property var sessions: []
    property int sessionIndex: 0
    property bool granted: false        // 認証が通った（SECURED では欄を消して ACCESS GRANTED）

    // セッションの一覧（/run/current-system/sw/share/wayland-sessions）。Hyprland を先頭に
    Process {
        running: true
        // 一覧の場所は theta-greeter が THETA_SESSIONS_DIR で渡す（NixOS のセッションの .desktop が並ぶ所）
        command: ["sh", "-c", "for f in \"${THETA_SESSIONS_DIR:-/run/current-system/sw/share/wayland-sessions}\"/*.desktop; do [ -f \"$f\" ] || continue; n=$(grep -m1 '^Name=' \"$f\" | cut -d= -f2-); e=$(grep -m1 '^Exec=' \"$f\" | cut -d= -f2-); [ -n \"$e\" ] && echo \"$n|$e\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const list = text.trim().split("\n").filter(l => l.includes("|")).map(l => {
                    const i = l.indexOf("|");
                    return { name: l.slice(0, i) || l.slice(i + 1), exec: l.slice(i + 1) };
                }).filter(x => x.exec.trim() !== "");
                list.sort((a, b) => (a.name === "Hyprland" ? -1 : b.name === "Hyprland" ? 1 : a.name.localeCompare(b.name)));
                root.sessions = list.length ? list : [{ name: "Hyprland", exec: "start-hyprland" }];
            }
        }
    }

    function login() {
        if (busy) return;
        if (!Greetd.available) { message = "greetd につながっていません（試し表示）"; return; }
        busy = true;
        message = "";
        Greetd.createSession(user);
    }

    function launchSession() {
        const s = root.sessions[root.sessionIndex] ?? { exec: "start-hyprland" };
        const exec = s.exec && s.exec.trim() !== "" ? s.exec : "start-hyprland";
        // greetd はコマンドの部品を空白でつないで「exec <コマンド>」としてシェルで動かすので、1 行で渡す
        // （部品に分けると区切りが崩れて、何も起動せずに終わる）。
        // 起動役 THETA_SESSION（theta-greeter が渡す）が、文字の画面を紺一色にし、起動の文字を画面に出さずに起動する
        const mark = Quickshell.env("THETA_GREETER_MARK");
        if (mark) Quickshell.execDetached(["touch", mark]);
        const wrap = Quickshell.env("THETA_SESSION");
        const cmd = exec.replace(/'/g, "");
        Greetd.launch([wrap ? wrap + " " + cmd : "/bin/sh -c 'sleep 1; exec " + cmd + "'"],
                      ["PATH=/run/wrappers/bin:/etc/profiles/per-user/" + root.user + "/bin:/run/current-system/sw/bin",
                       "XDG_SESSION_TYPE=wayland"]);
    }

    // SECURED でログインが通ったとき：紋章（欄と ACCESS GRANTED も）が少し大きくなりながら消える。背景と空のバーは残す
    SequentialAnimation {
        id: leave
        PauseAnimation { duration: 600 }
        ParallelAnimation {
            NumberAnimation { target: scene; property: "sealOpacity"; to: 0; duration: 900; easing.type: Easing.InCubic }
            NumberAnimation { target: scene; property: "sealScale"; to: 1.12; duration: 900; easing.type: Easing.InCubic }
        }
        ScriptAction { script: root.launchSession() }
    }

    Connections {
        target: Greetd
        function onAuthMessage(msg, error, responseRequired, echoResponse) {
            if (responseRequired) Greetd.respond(win.agency ? aPass.text : passField.input.text);
            else if (error) root.message = msg;
        }
        function onAuthFailure(msg) {
            root.message = "認証に失敗しました。もう一度入力してください";
            passField.input.text = "";
            aPass.text = "";
            root.busy = false;
            Greetd.cancelSession();
        }
        function onReadyToLaunch() {
            root.granted = true;
            // SECURED：ACCESS GRANTED を見せてから、紋章が少し大きくなりながら消えて、それからセッションへ
            if (win.agency) leave.start();
            else root.launchSession();
        }
        function onError(err) {
            root.message = err;
            root.busy = false;
        }
    }

    FloatingWindow {
        id: win
        visible: true
        color: Theme.bg
        title: "Theta OS"

        readonly property string style: Theme.style
        readonly property bool agency: style === "agency"
        readonly property bool gazee: style === "gazee"
        readonly property real u: Math.max(0.6, height / 1080)

        Image {
            anchors.fill: parent
            source: Theme.t.wallpaper_path ? "file://" + Theme.t.wallpaper_path : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

        // ── 上：時計
        Column {
            visible: !win.agency
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: parent.height * 0.12 }
            spacing: 4 * win.u
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(Sys.now, "HH:mm")
                color: win.gazee ? "#FFFFFF" : Theme.fg
                style: win.gazee ? Text.Outline : Text.Raised
                styleColor: win.gazee ? "#1A1A1A" : "#000000"
                font { family: win.gazee ? Theme.ui : Theme.display; pixelSize: 120 * win.u; weight: win.gazee ? Font.Bold : Font.Light; letterSpacing: 4 }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(Sys.now, "yyyy.MM.dd  dddd")
                color: win.gazee ? "#FFFFFF" : Theme.muted
                style: win.gazee ? Text.Outline : Text.Normal
                styleColor: "#1A1A1A"
                font { family: Theme.mono; pixelSize: 20 * win.u; letterSpacing: 3 }
            }
        }

        // ── 真ん中：ログインの板
        Item {
            id: card
            visible: !win.agency
            width: 520 * win.u
            height: form.implicitHeight + 70 * win.u
            // GAZEE は壁紙の真ん中に大きなロゴがあるので、板を右に寄せる
            x: win.gazee ? parent.width * 0.64 - width / 2 + parent.width * 0.06 : (parent.width - width) / 2
            y: win.gazee ? parent.height * 0.36 : parent.height * 0.42

            // 枠（作りごとに）
            Chamfer {
                visible: win.agency
                anchors.fill: parent; cut: 18 * win.u; double: true
                fill: Qt.rgba(0.02, 0.06, 0.16, 0.88)
            }
            Rectangle {
                visible: win.gazee
                x: 10 * win.u; y: 10 * win.u; width: parent.width; height: parent.height
                color: "#59000000"
            }
            Rectangle {
                visible: win.gazee
                anchors.fill: parent
                color: Theme.panel
                border { width: 2; color: Theme.line }
                Bevel { anchors.margins: 2 }
            }
            Rectangle {
                visible: !win.agency && !win.gazee
                anchors.fill: parent
                color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.88)
                border { width: 1; color: Theme.accent }
            }

            // 見出し
            Rectangle {
                visible: win.gazee
                x: 14 * win.u; y: 14 * win.u
                width: tagText.implicitWidth + 28 * win.u; height: 30 * win.u
                color: Theme.accent
                border { width: 1; color: Theme.line }
                Bevel {}
                Text { id: tagText; anchors.centerIn: parent; text: "ログイン"; color: Theme.onAccent; font { family: Theme.ui; pixelSize: 16 * win.u; bold: true } }
            }

            Column {
                id: form
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 30 * win.u; topMargin: win.gazee ? 60 * win.u : 30 * win.u }
                spacing: 16 * win.u

                Row {
                    visible: !win.gazee
                    spacing: 12 * win.u
                    Text {
                        text: win.agency ? "⚠  AUTHORIZATION REQUIRED" : "THETA  //  AUTH"
                        color: Theme.accent
                        font { family: Theme.display; pixelSize: 24 * win.u; letterSpacing: 2 }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "認証が必要です"
                        color: Theme.muted
                        font { family: Theme.ui; pixelSize: 13 * win.u }
                    }
                }
                Rectangle { visible: !win.gazee; width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) }

                component Field: Item {
                    id: fld
                    property string label
                    property alias input: ti
                    width: form.width; height: 46 * win.u
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 120 * win.u
                        text: fld.label
                        color: win.gazee ? Theme.fg : Theme.accent
                        font { family: win.gazee ? Theme.ui : Theme.display; pixelSize: 16 * win.u; letterSpacing: win.gazee ? 0 : 1; bold: win.gazee }
                    }
                    Rectangle {
                        x: 130 * win.u; width: parent.width - 130 * win.u; height: parent.height
                        color: win.gazee ? "#FFFFFF" : Qt.rgba(0, 0, 0, 0.35)
                        border { width: win.gazee ? 0 : 1; color: ti.activeFocus ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4) }
                        Bevel { visible: win.gazee; sunken: true }
                        TextInput {
                            id: ti
                            anchors { fill: parent; leftMargin: 12 * win.u; rightMargin: 12 * win.u }
                            verticalAlignment: TextInput.AlignVCenter
                            color: win.gazee ? "#1A1A1A" : Theme.fg
                            selectionColor: Theme.accent
                            font { family: Theme.mono; pixelSize: 18 * win.u }
                            clip: true
                        }
                    }
                }

                Field { id: userField; label: win.gazee ? "ユーザー名" : "USER"; Component.onCompleted: { input.text = root.user; } }
                Field {
                    id: passField
                    label: win.gazee ? "パスワード" : "PASSWORD"
                    Component.onCompleted: { input.echoMode = TextInput.Password; input.forceActiveFocus(); }
                }

                // セッション（◀ ▶ で切り替え）
                Row {
                    spacing: 12 * win.u
                    Text { text: win.gazee ? "セッション" : "SESSION"; width: 118 * win.u; color: win.gazee ? Theme.fg : Theme.accent
                        font { family: win.gazee ? Theme.ui : Theme.display; pixelSize: 16 * win.u; bold: win.gazee } }
                    Text {
                        text: "◀  " + (root.sessions[root.sessionIndex]?.name ?? "Hyprland") + "  ▶"
                        color: Theme.fg
                        font { family: Theme.mono; pixelSize: 16 * win.u }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.sessionIndex = (root.sessionIndex + 1) % Math.max(1, root.sessions.length)
                        }
                    }
                }

                Text {
                    visible: root.message !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: root.message
                    color: Theme.launch
                    font { family: Theme.ui; pixelSize: 14 * win.u }
                }

                // ログインのボタン
                MouseArea {
                    width: parent.width; height: 48 * win.u
                    hoverEnabled: true
                    onClicked: { root.user = userField.input.text; root.login(); }
                    Rectangle {
                        anchors.fill: parent
                        color: parent.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent
                        Bevel { visible: win.gazee; sunken: parent.parent.pressed }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: root.busy ? (win.gazee ? "確認しています…" : "VERIFYING…") : (win.gazee ? "ログイン" : "AUTHENTICATE  ·  ログイン")
                        color: Theme.onAccent
                        font { family: win.gazee ? Theme.ui : Theme.display; pixelSize: 18 * win.u; letterSpacing: win.gazee ? 0 : 2; bold: win.gazee }
                    }
                }
            }
        }

        // Enter でログイン、Tab で欄を移る
        Shortcut { sequences: ["Return", "Enter"]; onActivated: { root.user = win.agency ? aUser.text : userField.input.text; root.login(); } }

        // ── SECURED：起動の画面の続き。同じ背景・空のバー・紋章のまま、紋章の下（進み具合があった所）に名前とパスワードの欄
        //    認証が通ったら欄を消して ACCESS GRANTED、紋章が少し大きくなりながら消える（leave）。デスクトップ側（AgencyIntro.qml）は背景と空のバーから本物へ薄れるだけ
        BootScene {
            id: scene
            visible: win.agency
            showBar: false
            readonly property real w: ro * f * 1.5            // 欄の幅（紋章より少し細く）
            readonly property real fs: Math.max(13, shortSide * 0.016)

            component AField: Rectangle {
                id: af
                property alias text: ti2.text
                property alias input: ti2
                property string label
                width: scene.w; height: scene.fs * 2.3
                x: scene.cx - width / 2
                color: Qt.rgba(0, 0, 0, 0.35)
                border { width: 1; color: ti2.activeFocus ? "#D9B45A" : Qt.rgba(0.85, 0.71, 0.35, 0.4) }
                opacity: root.granted ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 300 } }
                Text {
                    anchors { left: parent.left; leftMargin: scene.fs * 0.7; verticalCenter: parent.verticalCenter }
                    visible: ti2.text === "" && !ti2.activeFocus
                    text: af.label
                    color: "#7884A3"
                    font { family: Theme.display; pixelSize: scene.fs; letterSpacing: 2 }
                }
                TextInput {
                    id: ti2
                    anchors { fill: parent; leftMargin: scene.fs * 0.7; rightMargin: scene.fs * 0.7 }
                    verticalAlignment: TextInput.AlignVCenter
                    color: "#EEE6CF"
                    selectionColor: "#D9B45A"
                    font { family: Theme.mono; pixelSize: scene.fs * 1.05 }
                    clip: true
                    KeyNavigation.tab: af === aUser ? aPass : aUser
                }
            }
            AField { id: aUser; label: "USER"; y: scene.contentY; Component.onCompleted: text = root.user }
            AField {
                id: aPass; label: "PASSWORD"; y: aUser.y + aUser.height + scene.fs * 0.6
                Component.onCompleted: { input.echoMode = TextInput.Password; if (win.agency) input.forceActiveFocus(); }
            }
            Text {
                x: scene.cx - width / 2; y: aPass.y + aPass.height + scene.fs * 0.9
                text: root.granted ? "ACCESS GRANTED" : root.busy ? "VERIFYING…" : "ENTER  ▸  AUTHENTICATE"
                color: root.granted ? "#F6E3A1" : "#AEB7CC"
                font { family: Theme.display; pixelSize: scene.fs * (root.granted ? 1.5 : 0.9); letterSpacing: 3 }
            }
            // 失敗したとき（紋章の下）
            Text {
                visible: root.message !== ""
                x: scene.cx - width / 2; y: aPass.y + aPass.height + scene.fs * 3
                text: root.message
                color: Theme.launch
                font { family: Theme.ui; pixelSize: scene.fs }
            }
        }
        // 下のバーの右：セッション・再起動・電源オフ（SECURED）
        Row {
            visible: win.agency
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: 24; bottomMargin: 12 }
            spacing: 22
            opacity: root.granted ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 400 } }
            Text {
                text: "◀ " + (root.sessions[root.sessionIndex]?.name ?? "Hyprland") + " ▶"
                color: "#AEB7CC"
                font { family: Theme.mono; pixelSize: 13 }
                MouseArea { anchors.fill: parent; onClicked: root.sessionIndex = (root.sessionIndex + 1) % Math.max(1, root.sessions.length) }
            }
            Repeater {
                model: [["RESTART", ["systemctl", "reboot"]], ["POWER OFF", ["systemctl", "poweroff"]]]
                delegate: Text {
                    required property var modelData
                    text: modelData[0]
                    color: "#AEB7CC"
                    font { family: Theme.display; pixelSize: 14; letterSpacing: 2 }
                    MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(modelData[1]) }
                }
            }
        }

        // ── 右下：再起動・電源オフ
        Row {
            visible: !win.agency
            anchors { right: parent.right; bottom: parent.bottom; margins: 30 * win.u }
            spacing: 24 * win.u
            Repeater {
                model: [["再起動", ["systemctl", "reboot"]], ["電源オフ", ["systemctl", "poweroff"]]]
                delegate: Text {
                    required property var modelData
                    text: modelData[0]
                    color: win.gazee ? "#FFFFFF" : Theme.muted
                    style: win.gazee ? Text.Outline : Text.Normal
                    styleColor: "#1A1A1A"
                    font { family: Theme.ui; pixelSize: 15 * win.u }
                    MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(modelData[1]) }
                }
            }
        }

        // 左下：ホスト名とテーマ
        Text {
            visible: !win.agency
            anchors { left: parent.left; bottom: parent.bottom; margins: 30 * win.u }
            text: Sys.host.toUpperCase() + "  ·  THEME " + Theme.label
            color: win.gazee ? "#FFFFFF" : Theme.faint
            style: win.gazee ? Text.Outline : Text.Normal
            styleColor: "#1A1A1A"
            font { family: Theme.mono; pixelSize: 13 * win.u; letterSpacing: 2 }
        }
    }
}
