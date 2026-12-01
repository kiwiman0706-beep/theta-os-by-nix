import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

// SECURED の紋章の内側：時計と CPU・メモリ・ディスクの円弧メーター。
// 位置と大きさは壁紙の紋章（theme の wallpaper.seal）に合わせる。クリックは下へ通す。
PanelWindow {
    id: core
    readonly property var geo: Theme.t.wallpaper?.seal ?? ({})
    readonly property real sh: screen ? screen.height : 1080
    readonly property real sw: screen ? screen.width : 1920
    readonly property real u: sh / 1080
    // 壁紙側：R = h*r、内盤の半径 = R*0.70 - 4u
    readonly property real ri: sh * (geo.r ?? 0.33) * 0.70 - 4 * u
    readonly property real cyAbs: sh * (geo.cy ?? 0.52)

    anchors { top: true; left: true }
    margins { left: Math.round(sw / 2 - ri); top: Math.round(cyAbs - ri) }
    implicitWidth: Math.round(ri * 2)
    implicitHeight: Math.round(ri * 2)
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "theta-core"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    readonly property int sec: Sys.now.getSeconds()
    readonly property var days: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    readonly property color gold: Theme.accent
    readonly property color warn: Theme.launch

    // ── 秒の目盛り（60 本）
    Repeater {
        model: 60
        delegate: Item {
            required property int index
            anchors.fill: parent
            rotation: index * 6
            Rectangle {
                x: core.ri - width / 2
                y: core.ri * 0.04
                width: index % 5 === 0 ? 3 * core.u : 1.5 * core.u
                height: (index % 5 === 0 ? 14 : 7) * core.u
                color: index <= core.sec ? core.gold : Qt.rgba(core.gold.r, core.gold.g, core.gold.b, 0.25)
                Behavior on color { ColorAnimation { duration: 200 } }
            }
        }
    }
    // 回る秒の印
    Item {
        anchors.fill: parent
        rotation: core.sec * 6
        Behavior on rotation { RotationAnimation { duration: 300; direction: RotationAnimation.Clockwise; easing.type: Easing.OutCubic } }
        Rectangle {
            x: core.ri - width / 2; y: core.ri * 0.015
            width: 8 * core.u; height: 8 * core.u; rotation: 45
            color: Theme.highlight
        }
    }

    // ── 円弧メーター
    component Arc: Shape {
        id: arc
        property real radius
        property real value: 0
        property color tint
        property real thick: 7 * core.u
        property real shown: Math.max(0, Math.min(1, value))
        Behavior on shown { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(1, 1, 1, 0.07)
            strokeWidth: arc.thick
            capStyle: ShapePath.FlatCap
            PathAngleArc { centerX: core.ri; centerY: core.ri; radiusX: arc.radius; radiusY: arc.radius; startAngle: 135; sweepAngle: 270 }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: arc.value > 0.85 ? core.warn : arc.tint
            strokeWidth: arc.thick
            capStyle: ShapePath.FlatCap
            PathAngleArc { centerX: core.ri; centerY: core.ri; radiusX: arc.radius; radiusY: arc.radius; startAngle: 135; sweepAngle: 270 * arc.shown }
        }
    }

    Arc { radius: core.ri * 0.85; value: Sys.cpu / 100; tint: Theme.accent2 }
    Arc { radius: core.ri * 0.79; value: Sys.mem / 100; tint: core.gold }
    Arc { radius: core.ri * 0.73; value: Sys.disk / 100; tint: Theme.muted }

    // ── 中央：θ・時刻・日付
    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -core.ri * 0.06
        spacing: 2 * core.u
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "θ  THETA"
            color: core.gold
            font { family: Theme.display; pixelSize: 17 * core.u; letterSpacing: 3 }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4 * core.u
            Text {
                id: hm
                text: Qt.formatDateTime(Sys.now, "HH:mm")
                color: Theme.fg
                font { family: Theme.display; pixelSize: 84 * core.u; letterSpacing: 2 }
                style: Text.Raised; styleColor: "#000000"
            }
            Text {
                anchors.baseline: hm.baseline
                text: Sys.pad(core.sec)
                color: core.gold
                font { family: Theme.display; pixelSize: 28 * core.u }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(Sys.now, "yyyy.MM.dd") + "  " + core.days[Sys.now.getDay()]
            color: Theme.muted
            font { family: Theme.mono; pixelSize: 16 * core.u; letterSpacing: 2 }
        }
    }

    // ── 下の開いた所：凡例
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: core.ri * 1.38
        spacing: 3 * core.u
        Repeater {
            model: [
                { label: "CPU",  value: Sys.cpu,  tint: Theme.accent2 },
                { label: "MEM",  value: Sys.mem,  tint: core.gold },
                { label: "DISK", value: Sys.disk, tint: Theme.muted }
            ]
            delegate: Row {
                required property var modelData
                spacing: 8 * core.u
                Rectangle { width: 10 * core.u; height: 4 * core.u; anchors.verticalCenter: parent.verticalCenter
                    color: modelData.value > 85 ? core.warn : modelData.tint }
                Text { text: modelData.label; width: 40 * core.u; color: Theme.muted; font { family: Theme.mono; pixelSize: 13 * core.u } }
                Text { text: modelData.value + "%"; width: 40 * core.u; horizontalAlignment: Text.AlignRight
                    color: modelData.value > 85 ? core.warn : Theme.fg; font { family: Theme.mono; pixelSize: 13 * core.u } }
            }
        }
    }
}
