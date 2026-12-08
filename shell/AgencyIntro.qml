import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// ログインした直後の演出（SECURED）。ログイン画面の最後と同じ場面（紋章の消えた背景と空のバー）から、
// それが薄れて、下の本物（地図・上下のバー）が見えてくる。紋章が大きくなりながら消えるのはログイン画面の側（greeter.qml）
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
        sealOpacity: 0
    }
    SequentialAnimation {
        id: play
        PauseAnimation { duration: 300 }
        NumberAnimation { target: scene; property: "opacity"; to: 0; duration: 700; easing.type: Easing.InOutQuad }
        ScriptAction { script: intro.visible = false }
    }
}
