import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

// SECURED の紋章。壁紙はただのベルベットで、ここが紋章ごと描く。
//   外輪（金のギザギザ）・帯（本物の情報を一周させる文字）・青い光の輪
//   内盤：時計、秒の目盛り、CPU／メモリ／ディスクの円弧メーター
// 内盤を押すと theme の core.click（初めは btop）を開く。それ以外のクリックは下へ通す。
PanelWindow {
    id: core
    readonly property var cfg: Theme.t.core ?? ({})
    readonly property real sh: screen ? screen.height : 1080
    readonly property real sw: screen ? screen.width : 1920
    readonly property real u: sh / 1080
    readonly property real ro: sh * (cfg.r ?? 0.33)          // 外輪の半径
    readonly property real r1: ro * 0.91                      // 帯の外側
    readonly property real r2: ro * 0.70                      // 帯の内側
    readonly property real ri: r2 - 4 * u                    // 内盤
    readonly property real half: ro * 1.36                    // 光の輪まで入る大きさ
    readonly property real c: half                           // 窓の中の中心

    anchors { top: true; left: true }
    margins { left: Math.round(sw / 2 - half); top: Math.round(sh * (cfg.cy ?? 0.52) - half) }
    implicitWidth: Math.round(half * 2)
    implicitHeight: Math.round(half * 2)
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "theta-core"
    exclusionMode: ExclusionMode.Ignore
    mask: Region { item: hit }

    readonly property int sec: Sys.now.getSeconds()
    readonly property var days: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    readonly property color gold: Theme.accent
    readonly property color warn: Theme.launch

    // ── 帯の文字：初めは本物の情報（ホスト・利用者・IP・カーネル・テーマ）
    readonly property string ringText: {
        const fixed = cfg.ring;
        if (fixed && fixed !== "auto") return fixed.toUpperCase();
        const parts = [
            "THETA",
            "HOST " + Sys.host,
            "USER " + Sys.user,
            Sys.net !== "" ? "NET " + Sys.net.replace(/\/\d+$/, "") : "NET OFFLINE",
            "KERNEL " + Sys.kernel.split("-")[0],
            "THEME " + Theme.label
        ];
        return parts.join("  ·  ").toUpperCase() + "  ·  ";
    }

    // ── 光の輪と目印
    Repeater {
        model: [1.32, 1.18, 1.08]
        delegate: Shape {
            required property real modelData
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "transparent"
                strokeColor: Qt.rgba(Theme.accent2.r, Theme.accent2.g, Theme.accent2.b, 0.12)
                strokeWidth: 6 * core.u
                PathAngleArc { centerX: core.c; centerY: core.c; radiusX: core.ro * modelData; radiusY: core.ro * modelData; startAngle: 0; sweepAngle: 360 }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: Qt.rgba(0.6, 0.82, 1, 0.35)
                strokeWidth: 1.2 * core.u
                PathAngleArc { centerX: core.c; centerY: core.c; radiusX: core.ro * modelData; radiusY: core.ro * modelData; startAngle: 0; sweepAngle: 360 }
            }
        }
    }
    Repeater {
        model: 8
        delegate: Rectangle {
            required property int index
            readonly property real a: index * Math.PI / 4
            width: 9 * core.u; height: width; rotation: 45
            x: core.c + core.ro * 1.18 * Math.cos(a) - width / 2
            y: core.c + core.ro * 1.18 * Math.sin(a) - height / 2
            color: Theme.accent2
        }
    }

    // ── 金の外輪（ギザギザ）と影
    readonly property var rosette: {
        const pts = [], n = 72;
        for (let i = 0; i <= n * 2; i++) {
            const rr = i % 2 === 0 ? ro : ro * 0.955;
            const a = Math.PI * i / n;
            pts.push(Qt.point(c + rr * Math.cos(a), c + rr * Math.sin(a)));
        }
        return pts;
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        // 影（右下に落ちる）
        ShapePath {
            fillColor: Qt.rgba(0, 0, 0, 0.45)
            strokeColor: "transparent"
            PathPolyline { path: core.rosette.map(p => Qt.point(p.x + 8 * core.u, p.y + 16 * core.u)) }
        }
        // 金
        ShapePath {
            strokeColor: "#281C08"
            strokeWidth: 1.5 * core.u
            fillGradient: LinearGradient {
                x1: core.c; y1: core.c - core.ro; x2: core.c; y2: core.c + core.ro
                GradientStop { position: 0.00; color: "#FFF4C4" }
                GradientStop { position: 0.20; color: "#E9C979" }
                GradientStop { position: 0.45; color: "#B8923A" }
                GradientStop { position: 0.62; color: "#7A5A20" }
                GradientStop { position: 0.82; color: "#C9A24A" }
                GradientStop { position: 1.00; color: "#F2D98E" }
            }
            PathPolyline { path: core.rosette }
        }
        // 帯（濃紺）
        ShapePath {
            fillColor: "#0A1838"
            strokeColor: "#281C08"
            strokeWidth: 1 * core.u
            PathAngleArc { centerX: core.c; centerY: core.c; radiusX: core.r1; radiusY: core.r1; startAngle: 0; sweepAngle: 360 }
        }
        // 帯の金の細線（外・内）
        ShapePath {
            fillColor: "transparent"
            strokeColor: core.gold
            strokeWidth: 2.5 * core.u
            PathAngleArc { centerX: core.c; centerY: core.c; radiusX: core.r1 - 6 * core.u; radiusY: core.r1 - 6 * core.u; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: core.gold
            strokeWidth: 2.5 * core.u
            PathAngleArc { centerX: core.c; centerY: core.c; radiusX: core.r2 + 5 * core.u; radiusY: core.r2 + 5 * core.u; startAngle: 0; sweepAngle: 360 }
        }
        // 内盤（深い青）
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: core.c; centerY: core.c; centerRadius: core.ri
                focalX: core.c; focalY: core.c
                GradientStop { position: 0.0; color: "#163C78" }
                GradientStop { position: 0.55; color: "#0B2050" }
                GradientStop { position: 1.0; color: "#040C22" }
            }
            PathAngleArc { centerX: core.c; centerY: core.c; radiusX: core.ri; radiusY: core.ri; startAngle: 0; sweepAngle: 360 }
        }
    }

    // ── 帯の文字（1 文字ずつ円周に置く）
    FontMetrics { id: fm; font { family: Theme.display; pixelSize: core.ro * 0.105; weight: Font.DemiBold } }
    readonly property var glyphs: {
        // フォントの大きさや読み込みが変わったら計算し直す（advanceWidth() だけでは追いかけないため）
        if (fm.height <= 0 || fm.font.pixelSize <= 0) return [];
        const rt = (r1 + r2) / 2;
        const circ = 2 * Math.PI * rt;
        const unit = ringText;
        const unitW = fm.advanceWidth(unit) * 1.08;
        const reps = Math.max(1, Math.min(4, Math.round(circ / Math.max(1, unitW))));
        const text = unit.repeat(reps);
        const widths = [];
        let total = 0;
        for (const ch of text) { const w = fm.advanceWidth(ch) * 1.08; widths.push(w); total += w; }
        const k = circ / total;
        const out = [];
        // 最初の語（THETA など）が真上の中央に来るように始める
        const first = unit.split("  ·  ")[0];
        let ang = -90 - (fm.advanceWidth(first) * 1.08 * k / rt) * 90 / Math.PI;
        let i = 0;
        for (const ch of text) {
            const cw = widths[i++] * k;
            const mid = ang + (cw / 2 / rt) * 180 / Math.PI;
            if (ch.trim() !== "") out.push({ ch: ch, a: mid });
            ang += (cw / rt) * 180 / Math.PI;
        }
        return out;
    }
    Repeater {
        model: core.glyphs
        delegate: Text {
            required property var modelData
            readonly property real rt: (core.r1 + core.r2) / 2
            readonly property real rad: modelData.a * Math.PI / 180
            x: core.c + rt * Math.cos(rad) - width / 2
            y: core.c + rt * Math.sin(rad) - height / 2
            rotation: modelData.a + 90
            text: modelData.ch
            color: "#E9C979"
            style: Text.Raised; styleColor: "#3A2A0C"
            font: fm.font
        }
    }

    // ── 内盤の中身（中心に置いた正方形の中で描く）
    Item {
        id: dial
        x: core.c - core.ri; y: core.c - core.ri
        width: core.ri * 2; height: core.ri * 2

        // 押せる所（内盤）。押すとシステムモニター
        MouseArea {
            id: hit
            anchors.fill: parent
            anchors.margins: core.ri * 0.18
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(core.cfg.click ?? ["kitty", "-e", "btop"])
        }

        // 秒の目盛り（60 本）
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

        // 円弧メーター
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

        // 中央：THETA・時刻・日付
        Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -core.ri * 0.06
            spacing: 2 * core.u
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "THETA"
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

        // 下の開いた所：凡例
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

    // 動く壁紙と音のグラフ（いちばん上に重ねる。クリックは下へ通す）
    Ambient { z: 100 }
}
