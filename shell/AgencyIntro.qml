import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// ログインした直後の演出（SECURED）。ログイン画面と同じ場面（BootScene）から始めて、
//   1. 紋章が少し大きくなりながら消える
//   2. 背景と空のバーが薄れて、下の本物（地図・上下のバー）が見えてくる
// ログインごとに 1 回だけ（テーマの切り替えでシェルを読み直したときは出さない）。
PanelWindow {
    id: intro
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "theta-intro"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}                       // 押しても下へ通す
    visible: false

    readonly property string mark: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/theta-intro-done"
    FileView {
        path: intro.mark
        printErrors: false
        onLoadFailed: { intro.visible = true; play.start(); Quickshell.execDetached(["touch", intro.mark]); }
    }

    BootScene {
        id: scene
        anchors.fill: parent
        showBar: false
        Text {
            id: hello
            x: scene.cx - width / 2; y: scene.contentY + scene.shortSide * 0.02
            text: (Quickshell.env("USER") ?? "") !== "" ? "WELCOME,  " + Quickshell.env("USER").toUpperCase() : "WELCOME"
            color: "#F6E3A1"
            font { family: Theme.display; pixelSize: Math.max(16, scene.shortSide * 0.028); letterSpacing: 3 }
        }
    }
    SequentialAnimation {
        id: play
        PauseAnimation { duration: 700 }
        ParallelAnimation {
            NumberAnimation { target: scene; property: "sealOpacity"; to: 0; duration: 900; easing.type: Easing.InCubic }
            NumberAnimation { target: scene; property: "sealScale"; to: 1.12; duration: 900; easing.type: Easing.InCubic }
        }
        NumberAnimation { target: scene; property: "opacity"; to: 0; duration: 700; easing.type: Easing.InOutQuad }
        ScriptAction { script: intro.visible = false }
    }
}
