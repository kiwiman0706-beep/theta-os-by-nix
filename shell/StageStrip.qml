import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland

// ステージマネージャの左の列：しまってあるアプリを、窓の縮小図を重ねた束で並べる（最近使った順・6 つまで）。押すと真ん中と入れ替える
PanelWindow {
    id: strip
    anchors { left: true; top: true; bottom: true }
    implicitWidth: Stage.stripW
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "theta-stage"
    readonly property var mon: Hyprland.monitorFor(strip.screen)
    visible: Stage.on && mon !== null && mon === Hyprland.focusedMonitor
    mask: Region { item: col }

    readonly property color gold: Theme.accent
    readonly property real aspect: strip.screen ? strip.screen.width / Math.max(1, strip.screen.height) : 1.6
    readonly property var groups: {
        const _ = Hyprland.toplevels.values; // 窓の出入りで描き直す
        const __ = Stage.recent;
        return Stage.groups(Hyprland.focusedWorkspace?.id ?? 1).slice(0, 6);
    }

    Column {
        id: col
        anchors.centerIn: parent
        spacing: 22
        Repeater {
            model: strip.groups
            delegate: MouseArea {
                id: g
                required property var modelData
                width: Stage.stripW - 40
                height: width / strip.aspect + 26
                hoverEnabled: true
                onClicked: Stage.bring(modelData.cls)
                readonly property var entry: DesktopEntries.heuristicLookup(modelData.cls)

                Item {
                    id: stack
                    width: parent.width; height: parent.width / strip.aspect
                    scale: g.containsMouse ? 1.06 : 1
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    transform: Rotation { origin.x: 0; origin.y: stack.height / 2; axis { x: 0; y: 1; z: 0 } angle: g.containsMouse ? 0 : 16
                        Behavior on angle { NumberAnimation { duration: 160 } } }
                    // 同じアプリの窓を 3 枚まで、少しずつずらして重ねる
                    Repeater {
                        model: g.modelData.wins.slice(0, 3).reverse()
                        delegate: Item {
                            required property var modelData
                            required property int index
                            readonly property int depth: Math.min(3, g.modelData.wins.length) - 1 - index
                            x: depth * 7; y: -depth * 6
                            width: stack.width - 14; height: stack.height - 12
                            opacity: 1 - depth * 0.18
                            ScreencopyView {
                                anchors.fill: parent
                                captureSource: modelData.wayland
                                live: false
                                constraintSize: Qt.size(width * 2, height * 2)
                            }
                            Rectangle {
                                anchors.fill: parent; color: "transparent"; radius: Theme.radius
                                border.color: g.containsMouse ? strip.gold : Qt.rgba(strip.gold.r, strip.gold.g, strip.gold.b, 0.35)
                                border.width: g.containsMouse ? 2 : 1
                            }
                        }
                    }
                    IconImage {
                        anchors { left: parent.left; bottom: parent.bottom; leftMargin: -6; bottomMargin: -6 }
                        implicitSize: 30
                        source: g.entry ? Quickshell.iconPath(g.entry.icon, true) : ""
                        visible: source !== ""
                    }
                }
                Text {
                    anchors { top: stack.bottom; topMargin: 8; left: parent.left; leftMargin: 26; right: parent.right }
                    text: (g.entry?.name ?? g.modelData.cls) + (g.modelData.wins.length > 1 ? "  ×" + g.modelData.wins.length : "")
                    elide: Text.ElideRight
                    color: g.containsMouse ? Theme.fg : Theme.muted
                    font { family: Theme.ui; pixelSize: 12 }
                }
            }
        }
    }
}
