import QtQuick
import QtQuick.Shapes
import QtQuick.Particles
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.UPower
import Quickshell.Services.Mpris

// SECURED のデスクトップに重ねる「動く壁紙」と「音のグラフ」（紋章・世界地図のどちらの上にも）
//   動く壁紙：ベルベットの上を、青と金の淡い光がゆっくり流れ、金の粒が静かに漂う
//   音のグラフ：音楽・動画を再生している間だけ、ドックの上に金の細い棒（cava）
// 電池で動いているとき・全画面のアプリがあるとき・VM（ソフトウェア描画）では止める。入・切は theta-theme live
Item {
    id: amb
    anchors.fill: parent

    readonly property bool vm: Quickshell.env("LIBGL_ALWAYS_SOFTWARE") === "1"
    readonly property bool enabled: (Theme.t.live ?? true) && !vm
    readonly property bool onBattery: UPower.onBattery
    readonly property bool fullscreen: Hyprland.focusedWorkspace?.hasFullscreen ?? false
    readonly property bool moving: enabled && !onBattery && !fullscreen
    readonly property color gold: Theme.accent
    readonly property color blue: Theme.accent2

    // ── 流れる光（大きな、ぼんやりした丸い光を 2 つ）
    component Glow: Shape {
        id: gl
        property color tint
        property real r: 600
        property int period: 60000
        property real x0; property real y0; property real x1; property real y1
        width: r * 2; height: r * 2
        x: x0; y: y0
        opacity: amb.enabled ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 1200 } }
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: gl.r; centerY: gl.r; centerRadius: gl.r
                focalX: gl.r; focalY: gl.r
                GradientStop { position: 0; color: Qt.rgba(gl.tint.r, gl.tint.g, gl.tint.b, 0.13) }
                GradientStop { position: 0.5; color: Qt.rgba(gl.tint.r, gl.tint.g, gl.tint.b, 0.05) }
                GradientStop { position: 1; color: "transparent" }
            }
            PathAngleArc { centerX: gl.r; centerY: gl.r; radiusX: gl.r; radiusY: gl.r; startAngle: 0; sweepAngle: 360 }
        }
        SequentialAnimation on x {
            running: amb.enabled; paused: !amb.moving; loops: Animation.Infinite
            NumberAnimation { to: gl.x1; duration: gl.period; easing.type: Easing.InOutSine }
            NumberAnimation { to: gl.x0; duration: gl.period; easing.type: Easing.InOutSine }
        }
        SequentialAnimation on y {
            running: amb.enabled; paused: !amb.moving; loops: Animation.Infinite
            NumberAnimation { to: gl.y1; duration: gl.period * 0.8; easing.type: Easing.InOutSine }
            NumberAnimation { to: gl.y0; duration: gl.period * 0.8; easing.type: Easing.InOutSine }
        }
    }
    Glow {
        tint: amb.blue; r: amb.height * 0.75; period: 70000
        x0: -r * 0.6; y0: amb.height * 0.1 - r; x1: amb.width * 0.55 - r; y1: amb.height * 0.45 - r
    }
    Glow {
        tint: amb.gold; r: amb.height * 0.5; period: 90000
        x0: amb.width - r * 0.8; y0: amb.height * 0.7 - r; x1: amb.width * 0.35 - r; y1: amb.height * 0.3 - r
    }

    // ── 漂う金の粒
    ParticleSystem {
        id: dust
        anchors.fill: parent
        running: amb.enabled
        paused: !amb.moving
    }
    ImageParticle {
        system: dust
        source: "qrc:///particleresources/glowdot.png"
        color: Qt.rgba(amb.gold.r, amb.gold.g, amb.gold.b, 0.55)
        colorVariation: 0.08
        alpha: 0.8
        entryEffect: ImageParticle.Fade
    }
    Emitter {
        system: dust
        anchors.fill: parent
        emitRate: 2.5
        lifeSpan: 16000; lifeSpanVariation: 5000
        size: 7; sizeVariation: 5; endSize: 3
        velocity: AngleDirection { angle: 270; angleVariation: 40; magnitude: 7; magnitudeVariation: 5 }
    }
    Wander { system: dust; anchors.fill: parent; xVariance: 18; pace: 6 }

    // ── 音のグラフ（cava）：再生中だけ動かす
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)
    property var levels: []
    readonly property int bars: 64
    Process {
        id: cava
        running: amb.enabled && amb.playing && !amb.fullscreen
        command: ["sh", "-c",
            "cfg=\"${XDG_RUNTIME_DIR:-/tmp}/theta-cava.conf\"; printf '%s\\n' '[general]' 'bars = " + amb.bars + "' 'framerate = 30' 'sleep_timer = 3'"
            + " '[input]' 'method = pulse' '[output]' 'method = raw' 'raw_target = /dev/stdout' 'data_format = ascii'"
            + " 'ascii_max_range = 100' 'bar_delimiter = 59' 'frame_delimiter = 10' '[smoothing]' 'noise_reduction = 70' > \"$cfg\";"
            + " exec cava -p \"$cfg\""]
        stdout: SplitParser { onRead: data => amb.levels = data.split(";").filter(x => x !== "").map(x => parseInt(x) / 100) }
        onRunningChanged: if (!running) amb.levels = []
    }
    Row {
        id: graph
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 64 }
        spacing: 3
        opacity: amb.levels.length > 0 ? 0.42 : 0
        Behavior on opacity { NumberAnimation { duration: 600 } }
        readonly property real bw: Math.max(3, Math.min(9, (amb.width * 0.5) / amb.bars - spacing))
        Repeater {
            model: amb.bars
            delegate: Rectangle {
                required property int index
                width: graph.bw
                height: Math.max(2, (amb.levels[index] ?? 0) * 150)
                anchors.bottom: parent.bottom
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(amb.gold.r, amb.gold.g, amb.gold.b, 0.9) }
                    GradientStop { position: 1; color: Qt.rgba(amb.gold.r, amb.gold.g, amb.gold.b, 0.15) }
                }
            }
        }
    }
}
