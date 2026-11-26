import QtQuick

// GAZEE の立体の縁：左上が明るく右下が暗い。sunken で押し込まれた形に。
Item {
    id: b
    property bool sunken: false
    property int w: 2
    property color hi: Theme.highlight
    property color lo: Theme.line
    anchors.fill: parent

    Rectangle { x: 0; y: 0; width: parent.width; height: b.w; color: b.sunken ? b.lo : b.hi }
    Rectangle { x: 0; y: 0; width: b.w; height: parent.height; color: b.sunken ? b.lo : b.hi }
    Rectangle { x: 0; y: parent.height - b.w; width: parent.width; height: b.w; color: b.sunken ? b.hi : b.lo }
    Rectangle { x: parent.width - b.w; y: 0; width: b.w; height: parent.height; color: b.sunken ? b.hi : b.lo }
}
