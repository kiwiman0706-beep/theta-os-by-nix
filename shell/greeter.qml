import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

// Theta OS のログイン画面（greetd + cage の中で動く）。
// 今のテーマ（theta-theme が /var/lib/theta/greeter に置く shell.json と壁紙）で描く。
//   agency（SECURED）… 金縁の板に AUTHORIZATION REQUIRED
//   gazee            … 立体の窓に黄色い札「ログイン」
//   hud（DARK・LIGHT）… 計器盤の細い線
ShellRoot {
    id: root

    property string user: Theme.t.user ?? "kiwi"
    property string message: ""
    property bool busy: false
    property var sessions: []
    property int sessionIndex: 0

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

    Connections {
        target: Greetd
        function onAuthMessage(msg, error, responseRequired, echoResponse) {
            if (responseRequired) Greetd.respond(passField.input.text);
            else if (error) root.message = msg;
        }
        function onAuthFailure(msg) {
            root.message = "認証に失敗しました。もう一度入力してください";
            passField.input.text = "";
            root.busy = false;
            Greetd.cancelSession();
        }
        function onReadyToLaunch() {
            const s = root.sessions[root.sessionIndex] ?? { exec: "start-hyprland" };
            const exec = s.exec && s.exec.trim() !== "" ? s.exec : "start-hyprland";
            // greetd はコマンドの部品を空白でつないで「exec <コマンド>」としてシェルで動かすので、1 行で渡す
            // （部品に分けると区切りが崩れて、何も起動せずに終わる）。念のため 1 秒待ってから起動する
            Greetd.launch(["/bin/sh -c 'sleep 1; exec " + exec.replace(/'/g, "") + "'"],
                          ["PATH=/run/wrappers/bin:/etc/profiles/per-user/" + root.user + "/bin:/run/current-system/sw/bin",
                           "XDG_SESSION_TYPE=wayland"]);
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
        Shortcut { sequences: ["Return", "Enter"]; onActivated: { root.user = userField.input.text; root.login(); } }

        // ── 右下：再起動・電源オフ
        Row {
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
            anchors { left: parent.left; bottom: parent.bottom; margins: 30 * win.u }
            text: "θ THETA OS  ·  " + Sys.host + "  ·  THEME " + Theme.label
            color: win.gazee ? "#FFFFFF" : Theme.faint
            style: win.gazee ? Text.Outline : Text.Normal
            styleColor: "#1A1A1A"
            font { family: Theme.mono; pixelSize: 13 * win.u; letterSpacing: 2 }
        }
    }
}
