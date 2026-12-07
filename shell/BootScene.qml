import QtQuick
import QtQuick.Shapes
import Quickshell

// 起動の画面（Plymouth のテーマ "theta"）と同じ場面：ベルベットの背景・中身の空の上下のバー・金の紋章（カドゥケウス）。
// 紋章の下に見出し THETA TERMINAL、その下に横の進み具合（showBar）か、呼ぶ側の中身（contentY から）。いちばん下に警告の札。
// ログイン画面（greeter.qml、SECURED）と、ログインした直後の演出（AgencyIntro.qml）が使う。
// 絵は起動の画面のもの（/etc/plymouth/themes/theta。pkgs/theta-plymouth/render.py が作る）をそのまま使い、
// 大きさと位置も theta.script と同じ計算にして、起動 → ログイン → デスクトップで紋章が動かないようにする。
// 中身は、この部品の子として置く（座標は画面のまま。contentY が見出しの下）。
Item {
    id: scene
    anchors.fill: parent

    property string dir: Quickshell.env("THETA_BOOT_DIR") || "/etc/plymouth/themes/theta"
    property real progress: 1            // 横の進み具合（0〜1）
    property bool showBar: true          // 進み具合を出すか（ログイン画面は欄を出すので出さない）
    property real sealOpacity: 1         // 紋章（光の輪・菱形・進み具合・見出しも）
    property real sealScale: 1
    property bool showTitle: true
    default property alias content: inner.data

    // render.py の寸法（絵の一辺 SEAL、外輪 RO）と、theta.script と同じ置き方
    readonly property real seal: 1200
    readonly property real ro: 426
    readonly property real shortSide: Math.min(width, height)
    readonly property real f: shortSide * 0.22 / ro
    readonly property real cx: width / 2
    readonly property real cy: height * 0.37
    readonly property real below: cy + ro * f * 1.20          // 紋章の下の文字が始まる所
    readonly property real barW: Math.round(ro * f * 1.9)
    readonly property real barY: below + title.height + shortSide * 0.018
    readonly property real contentY: barY + shortSide * 0.012  // 呼ぶ側の中身（欄など）を置き始める所
    readonly property bool narrow: width < 1600

    // ── 背景
    Rectangle { anchors.fill: parent; color: "#071330" }
    Image {
        anchors.fill: parent
        source: "file://" + scene.dir + "/bg.png"
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
    }

    // ── 上下のバー（中身は空。AgencyBar・AgencyDock と同じ形）
    readonly property int tabW: narrow ? 400 : 520
    readonly property int dockW: narrow ? 240 : 312
    readonly property int slope: 26
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 46
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.005, 0.015, 0.045, 0.98) }
            GradientStop { position: 1; color: Qt.rgba(0.015, 0.035, 0.09, 0.96) }
        }
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 44
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.015, 0.035, 0.09, 0.96) }
            GradientStop { position: 1; color: Qt.rgba(0.005, 0.015, 0.045, 0.98) }
        }
    }
    Shape {
        id: bars
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        readonly property real x0: (scene.width - scene.tabW) / 2
        readonly property real d0: (scene.width - scene.dockW) / 2
        readonly property real by: scene.height - 44
        ShapePath {
            fillColor: Qt.rgba(0.015, 0.035, 0.09, 0.98)
            strokeColor: "#D9B45A"
            strokeWidth: 1.5
            startX: 0; startY: 46
            PathLine { x: bars.x0 - scene.slope; y: 46 }
            PathLine { x: bars.x0; y: 56 }
            PathLine { x: bars.x0 + scene.tabW; y: 56 }
            PathLine { x: bars.x0 + scene.tabW + scene.slope; y: 46 }
            PathLine { x: scene.width; y: 46 }
        }
        ShapePath {
            fillColor: Qt.rgba(0.015, 0.035, 0.09, 0.98)
            strokeColor: "#D9B45A"
            strokeWidth: 1.5
            startX: 0; startY: bars.by
            PathLine { x: bars.d0 - scene.slope; y: bars.by }
            PathLine { x: bars.d0; y: bars.by - 10 }
            PathLine { x: bars.d0 + scene.dockW; y: bars.by - 10 }
            PathLine { x: bars.d0 + scene.dockW + scene.slope; y: bars.by }
            PathLine { x: scene.width; y: bars.by }
        }
        // バーガンディの縁（金の線のすぐ内側。AgencyBar・AgencyDock と同じ）
        ShapePath {
            fillColor: "transparent"; strokeColor: "#7E1F2C"; strokeWidth: 2
            startX: 0; startY: 42
            PathLine { x: bars.x0 - scene.slope - 1.5; y: 42 }
            PathLine { x: bars.x0 - 1.5; y: 52 }
            PathLine { x: bars.x0 + scene.tabW + 1.5; y: 52 }
            PathLine { x: bars.x0 + scene.tabW + scene.slope + 1.5; y: 42 }
            PathLine { x: scene.width; y: 42 }
        }
        ShapePath {
            fillColor: "transparent"; strokeColor: "#7E1F2C"; strokeWidth: 2
            startX: 0; startY: bars.by + 4
            PathLine { x: bars.d0 - scene.slope - 1.5; y: bars.by + 4 }
            PathLine { x: bars.d0 - 1.5; y: bars.by - 6 }
            PathLine { x: bars.d0 + scene.dockW + 1.5; y: bars.by - 6 }
            PathLine { x: bars.d0 + scene.dockW + scene.slope + 1.5; y: bars.by + 4 }
            PathLine { x: scene.width; y: bars.by + 4 }
        }
    }

    // ── いちばん下：警告の札（⚠ と注意書き。起動の画面と同じ絵）
    Image {
        source: "file://" + scene.dir + "/notice.png"
        x: scene.cx - width / 2; y: scene.height - 44 - 18 - height
        opacity: scene.sealOpacity
    }

    // ── 紋章
    Item {
        id: sealBox
        anchors.fill: parent
        opacity: scene.sealOpacity
        scale: scene.sealScale
        transformOrigin: Item.Center

        component Pic: Image {
            readonly property real size: scene.seal * scene.f
            x: scene.cx - size / 2; y: scene.cy - size / 2
            width: size; height: size
            smooth: true; mipmap: true
        }
        Pic {
            source: "file://" + scene.dir + "/halo.png"
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                NumberAnimation { from: 1; to: 0.3; duration: 1130; easing.type: Easing.InOutSine }
                NumberAnimation { from: 0.3; to: 1; duration: 1130; easing.type: Easing.InOutSine }
            }
        }
        Pic { source: "file://" + scene.dir + "/seal.png" }
        // 金の外輪を走る光（起動の画面と同じ：5° ずつ 72 歩で一周 2.4 秒、2 秒休む）
        Pic {
            id: glint
            property real phase: 0
            source: "file://" + scene.dir + "/glint.png"
            rotation: Math.floor(phase * 72) % 72 * 5
            opacity: Math.sin(phase * Math.PI)
            visible: phase > 0 && phase < 1
            SequentialAnimation on phase {
                loops: Animation.Infinite
                PauseAnimation { duration: 500 }
                NumberAnimation { from: 0; to: 1; duration: 2400 }
                PauseAnimation { duration: 1500 }
            }
        }
        // 外を回る 8 つの青い菱形
        Item {
            anchors.fill: parent
            property real turn: 0
            NumberAnimation on turn { from: 0; to: 2 * Math.PI; duration: 220 * 2 * Math.PI * 1000 / 50; loops: Animation.Infinite }
            Repeater {
                model: 8
                delegate: Rectangle {
                    required property int index
                    readonly property real a: parent.turn + index * Math.PI / 4
                    width: 9 * 1.2 * scene.f / 1; height: width; rotation: 45
                    x: scene.cx + scene.ro * scene.f * 1.16 * Math.cos(a) - width / 2
                    y: scene.cy + scene.ro * scene.f * 1.16 * Math.sin(a) - height / 2
                    color: "#4FA8E8"
                }
            }
        }
        // 紋章の下の見出し「THETA TERMINAL」（起動の画面と同じ位置）
        Image {
            id: title
            visible: scene.showTitle
            source: "file://" + scene.dir + "/title.png"
            width: implicitWidth * scene.f; height: implicitHeight * scene.f
            x: scene.cx - width / 2
            y: scene.below
            smooth: true; mipmap: true
        }
        // 横の進み具合（起動の画面と同じ）
        Item {
            visible: scene.showBar
            x: scene.cx - scene.barW / 2; y: scene.barY
            width: scene.barW; height: 3
            Rectangle { anchors.fill: parent; color: Qt.rgba(0.54, 0.42, 0.16, 0.43) }
            Rectangle { width: parent.width * Math.max(0, Math.min(1, scene.progress)); height: parent.height; color: "#D9B45A" }
        }
        // 中身（呼ぶ側が置く。座標は画面のまま）
        Item { id: inner; anchors.fill: parent }
    }
}
