import QtQuick
import QtQuick.Shapes

// 角を斜めに切った板（SECURED）。金の細線、内側にもう 1 本の細線（二重線）。
// テーマの shape.chamfer（切る量の倍率。0 で四角）・shape.double（二重線を使うか）・shape.line（線の太さの上限）で、全部の板をまとめて変えられる
Item {
    id: ch
    property real cut: 10
    readonly property real cutE: cut * Theme.cutK
    readonly property bool doubleE: ch.double && Theme.doubleLine
    readonly property real swE: Math.min(ch.strokeWidth, Theme.lineMax)
    // どの角を切るか
    property bool tl: true
    property bool tr: true
    property bool bl: true
    property bool br: true
    property color fill: "transparent"
    property color stroke: Theme.accent
    property real strokeWidth: 1.5
    property bool double: false
    property color innerStroke: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)

    function path(inset) {
        const w = width - inset * 2, h = height - inset * 2, c = Math.max(0, cutE - inset * 0.6);
        const x0 = inset, y0 = inset;
        return [
            [x0 + (tl ? c : 0), y0], [x0 + w - (tr ? c : 0), y0], [x0 + w, y0 + (tr ? c : 0)],
            [x0 + w, y0 + h - (br ? c : 0)], [x0 + w - (br ? c : 0), y0 + h], [x0 + (bl ? c : 0), y0 + h],
            [x0, y0 + h - (bl ? c : 0)], [x0, y0 + (tl ? c : 0)]
        ];
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: ch.fill
            strokeColor: ch.stroke
            strokeWidth: ch.swE
            joinStyle: ShapePath.MiterJoin
            PathPolyline { path: ch.path(ch.swE / 2).map(p => Qt.point(p[0], p[1])).concat([Qt.point(ch.path(ch.swE / 2)[0][0], ch.path(ch.swE / 2)[0][1])]) }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: ch.doubleE ? ch.innerStroke : "transparent"
            strokeWidth: 1
            PathPolyline { path: ch.path(4).map(p => Qt.point(p[0], p[1])).concat([Qt.point(ch.path(4)[0][0], ch.path(4)[0][1])]) }
        }
    }
}
