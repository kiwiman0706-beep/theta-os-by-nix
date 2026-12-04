import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// 左右の端のタブ（HomeHatch のように）。上下のバーの間に細い帯を置き、タブを縦に並べる。
// 押すと、その側からドロワーが滑り出る。もう一度押す・外を押す・Esc で閉じる。
PanelWindow {
    id: rail
    property string side: "left"
    readonly property bool isLeft: side === "left"
    readonly property var tabs: isLeft ? Tabs.left : Tabs.right
    readonly property string openId: Ui.open.startsWith("tab:") && (Ui.screenName === "" || Ui.screenName === (screen?.name ?? "")) ? Ui.open.slice(4) : ""
    readonly property var openTab: openId !== "" ? tabs.find(t => t.id === openId) ?? null : null

    anchors { top: true; bottom: true; left: isLeft; right: !isLeft }
    implicitWidth: 32
    exclusiveZone: 32
    color: "transparent"
    WlrLayershell.namespace: "theta-rail"

    readonly property color gold: Theme.accent
    readonly property color goldDim: Qt.rgba(gold.r, gold.g, gold.b, 0.45)

    // 帯（内側の端に金の細線）
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: rail.isLeft ? Qt.rgba(0.02, 0.05, 0.13, 0.92) : Qt.rgba(0.04, 0.10, 0.24, 0.80) }
            GradientStop { position: 1; color: rail.isLeft ? Qt.rgba(0.04, 0.10, 0.24, 0.80) : Qt.rgba(0.02, 0.05, 0.13, 0.92) }
        }
        Rectangle { width: 1; height: parent.height; x: rail.isLeft ? parent.width - 1 : 0; color: rail.goldDim }
    }

    Column {
        y: 14
        width: parent.width
        spacing: 6
        Repeater {
            model: rail.tabs
            delegate: MouseArea {
                id: tab
                required property var modelData
                readonly property bool cur: rail.openId === modelData.id
                width: rail.width; height: label.implicitWidth + 44
                hoverEnabled: true
                onClicked: Ui.toggle("tab:" + modelData.id, rail.screen)
                Chamfer {
                    x: rail.isLeft ? 2 : 4; width: parent.width - 6; height: parent.height
                    cut: 7; tl: !rail.isLeft; bl: !rail.isLeft; tr: rail.isLeft; br: rail.isLeft
                    fill: tab.cur ? rail.gold : tab.containsMouse ? Qt.rgba(rail.gold.r, rail.gold.g, rail.gold.b, 0.14) : Qt.rgba(0.03, 0.08, 0.2, 0.9)
                    stroke: tab.cur ? rail.gold : rail.goldDim
                    strokeWidth: 1
                }
                Text {
                    anchors { horizontalCenter: parent.horizontalCenter; horizontalCenterOffset: rail.isLeft ? -1 : 1; top: parent.top; topMargin: 8 }
                    text: tab.modelData.icon ?? "󰓩"
                    color: tab.cur ? Theme.onAccent : rail.gold
                    font { family: "JetBrainsMono Nerd Font"; pixelSize: 15 }
                }
                // 名前は縦書き（左は下から上、右は上から下）
                Text {
                    id: label
                    anchors { centerIn: parent; verticalCenterOffset: 10; horizontalCenterOffset: rail.isLeft ? -1 : 1 }
                    rotation: rail.isLeft ? -90 : 90
                    text: tab.modelData.label ?? tab.modelData.id
                    color: tab.cur ? Theme.onAccent : Theme.fg
                    font { family: Theme.mono; pixelSize: 11; letterSpacing: 2 }
                }
            }
        }
    }

    // ── ドロワー（帯の内側から滑り出る）
    PanelWindow {
        id: drawer
        screen: rail.screen
        readonly property var tab: rail.openTab
        property var shownTab: null
        onTabChanged: if (tab) shownTab = tab
        visible: tab !== null || slide.running
        anchors { top: true; bottom: true; left: rail.isLeft; right: !rail.isLeft }
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 0
        implicitWidth: (shownTab?.width ?? 420) + 12
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "theta-drawer"
        WlrLayershell.keyboardFocus: tab !== null ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        mask: Region { item: panel }

        Item {
            id: panel
            width: w0
            height: parent.height - 16
            y: 8
            readonly property int w0: drawer.shownTab?.width ?? 420
            x: drawer.tab !== null ? (rail.isLeft ? 4 : 8) : (rail.isLeft ? -w0 - 8 : w0 + 20)
            Behavior on x { NumberAnimation { id: slide; duration: 200; easing.type: Easing.OutCubic } }
            focus: true
            Keys.onEscapePressed: Ui.close()

            Chamfer {
                anchors.fill: parent; cut: 14; double: true
                tl: !rail.isLeft; bl: !rail.isLeft; tr: rail.isLeft; br: rail.isLeft
                fill: Theme.glass
            }

            // 見出し
            Row {
                x: 18; y: 12
                spacing: 10
                Text { text: drawer.shownTab?.icon ?? ""; color: Theme.accent; font { family: "JetBrainsMono Nerd Font"; pixelSize: 18 } anchors.verticalCenter: parent.verticalCenter }
                Text { text: drawer.shownTab?.label ?? ""; color: Theme.accent; font { family: Theme.display; pixelSize: 19; letterSpacing: 2 } anchors.verticalCenter: parent.verticalCenter }
            }
            Rectangle { x: 16; y: 44; width: parent.width - 32; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4) }

            // 中身：全幅か半分を並べる。高さを決めていない最後の中身が残りいっぱい
            Flow {
                id: flow
                x: 14; y: 54
                width: parent.width - 28
                height: parent.height - 66
                spacing: 10
                Repeater {
                    model: drawer.shownTab?.items ?? []
                    delegate: Item {
                        id: cell
                        required property var modelData
                        required property int index
                        readonly property bool half: modelData.size === "half"
                        readonly property real fixedAbove: {
                            let h = 0;
                            const items = drawer.shownTab?.items ?? [];
                            for (let i = 0; i < index; i++) if (items[i].size !== "half" || i % 2 === 1) h += (items[i].height ?? 200) + flow.spacing;
                            return h;
                        }
                        width: half ? (flow.width - flow.spacing) / 2 : flow.width
                        height: modelData.height ?? Math.max(160, flow.height - fixedAbove)
                        Loader {
                            anchors.fill: parent
                            active: drawer.tab !== null || slide.running
                            source: ({ folder: "DrawerFolder.qml", clock: "DrawerClock.qml", clipboard: "DrawerClip.qml", web: "DrawerWeb.qml",
                                       calendar: "DrawerAccount.qml", mail: "DrawerAccount.qml" })[cell.modelData.type] ?? ""
                            onLoaded: item.conf = cell.modelData
                        }
                    }
                }
            }
        }
    }

    HyprlandFocusGrab {
        active: rail.openTab !== null
        windows: [rail, drawer]
        onCleared: Ui.close()
    }
}
