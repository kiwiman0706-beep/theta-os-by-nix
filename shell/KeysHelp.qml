import QtQuick
import Quickshell
import Quickshell.Wayland

// キーの一覧（ショートカットのヒント）。開く：Super+/ ・ 下のバー右の 󰌌 ／ 閉じる：Esc・どこかを押す・もう一度
// キーを変えたら、ここの一覧も直す（割り当ては modules/home/hyprland.nix の bind）
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: Ui.open === "keys" && (Ui.screenName === "" || Ui.screenName === (screen?.name ?? ""))
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "theta-keys"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property var groups: [
        { title: "よく使う", keys: [
            ["Super + Space", "検索（アプリ・ファイル・計算・操作）"],
            ["Super + D", "アプリの一覧"],
            ["Super + Enter", "ターミナル"],
            ["Super + E", "ファイル（Nautilus）"],
            ["Super + Ctrl + E", "ファイル（Yazi・キーボードで）"],
            ["Space（Nautilus で）", "中身をのぞく（プレビュー）"],
            ["Super + M", "声でアプリを起動"],
            ["Super + /", "このキーの一覧"] ] },
        { title: "窓", keys: [
            ["Super + Q", "閉じる"],
            ["Alt + Tab", "次の窓へ（Shift で前へ）"],
            ["Super + ← → ↑ ↓", "隣の窓へ"],
            ["Super + Shift + 矢印", "窓を動かす"],
            ["Super + F", "全画面"],
            ["Super + V", "浮かせる・戻す"],
            ["Super + J", "並びの向きを変える"],
            ["Super + B", "バーを隠す・戻す"] ] },
        { title: "デスクトップ", keys: [
            ["Super + Tab", "ミッションコントロール（3 本指で上）"],
            ["Super + 1〜9", "デスクトップを移る（3 本指で左右）"],
            ["Super + Shift + 1〜9", "窓をそのデスクトップへ"],
            ["Super + S", "ステージマネージャ"],
            ["タブに乗せる・押す", "左右の引き出し（押すとピン留め）"] ] },
        { title: "画面・文字", keys: [
            ["Print", "範囲を撮って書き込む"],
            ["Shift + Print", "画面全体をコピー"],
            ["Super + Shift + R", "録画の開始・停止"],
            ["Super + Shift + T", "範囲の文字を読み取る（OCR）"],
            ["Super + Shift + C", "画面の色を拾う"],
            ["Super + Shift + V", "コピーの履歴"],
            ["半角/全角・Ctrl + Space", "日本語入力の入・切"] ] },
        { title: "システム", keys: [
            ["Super + T", "テーマを選ぶ"],
            ["Super + Ctrl + L", "画面をロック"],
            ["Super + Shift + E", "ログアウト"],
            ["音量・明るさのキー", "そのまま効く"] ] }
    ]

    // 暗い幕。どこを押しても閉じる
    MouseArea {
        anchors.fill: parent
        onClicked: Ui.close()
        Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.55) }
    }
    Item {
        id: keys
        focus: true
        Keys.onPressed: e => { Ui.close(); e.accepted = true; }
    }
    onVisibleChanged: if (visible) keys.forceActiveFocus()

    Chamfer {
        id: panel
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 1040)
        height: Math.min(parent.height - 120, body.implicitHeight + 72)
        cut: 18; strokeWidth: 1.5
        stroke: Theme.accent
        fill: Theme.glass
        MouseArea { anchors.fill: parent }   // 板の上を押しても閉じない
        Text {
            x: 28; y: 18
            text: "󰌌  KEYBOARD SHORTCUTS"
            color: Theme.accent
            font { family: Theme.mono; pixelSize: 14; letterSpacing: 3 }
        }
        Text {
            anchors { right: parent.right; rightMargin: 28; top: parent.top; topMargin: 20 }
            text: "Super = ⊞ / ⌘ のキー   ·   Esc で閉じる"
            color: Theme.muted
            font { family: Theme.ui; pixelSize: 11 }
        }
        Flickable {
            anchors { fill: parent; topMargin: 52; leftMargin: 28; rightMargin: 28; bottomMargin: 20 }
            contentHeight: body.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Flow {
                id: body
                width: parent.width
                spacing: 22
                readonly property int cols: width > 900 ? 3 : width > 560 ? 2 : 1
                Repeater {
                    model: win.groups
                    delegate: Column {
                        required property var modelData
                        width: (body.width - body.spacing * (body.cols - 1)) / body.cols
                        spacing: 6
                        Text { text: modelData.title; color: Theme.accent; font { family: Theme.ui; pixelSize: 13; bold: true } }
                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35) }
                        Repeater {
                            model: modelData.keys
                            delegate: Row {
                                required property var modelData
                                width: parent.width
                                spacing: 10
                                Text {
                                    width: parent.width * 0.44
                                    text: modelData[0]
                                    color: Theme.fg
                                    wrapMode: Text.Wrap
                                    font { family: Theme.mono; pixelSize: 12 }
                                }
                                Text {
                                    width: parent.width * 0.56 - 10
                                    text: modelData[1]
                                    color: Theme.muted
                                    wrapMode: Text.Wrap
                                    font { family: Theme.ui; pixelSize: 12 }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
