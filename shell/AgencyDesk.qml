import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower

// SECURED のデスクトップ：左下に「SYSTEM STATUS」の板。時計とメーターは中央の紋章にあるので、
// ここにはそれ以外の実際の値（ネットワーク・カーネル・稼働時間など）を並べる。
PanelWindow {
    id: desk
    anchors { bottom: true; left: true }
    margins { bottom: 28; left: 28 }
    implicitWidth: 400
    implicitHeight: col.implicitHeight + 34
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "theta-desk"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    readonly property bool online: Sys.net !== ""

    Chamfer {
        anchors.fill: parent; cut: 14; double: true
        fill: Qt.rgba(0.02, 0.06, 0.16, 0.80)
    }

    Column {
        id: col
        x: 20; y: 16
        width: parent.width - 40
        spacing: 9

        Row {
            spacing: 10
            Text { text: "⚠"; color: Theme.accent; font { pixelSize: 19 } anchors.verticalCenter: parent.verticalCenter }
            Text { text: "SYSTEM STATUS"; color: Theme.accent; font { family: Theme.display; pixelSize: 21; letterSpacing: 2 } }
            Text { text: "LOCAL NODE"; color: Theme.muted; font { family: Theme.mono; pixelSize: 12; letterSpacing: 2 } anchors.verticalCenter: parent.verticalCenter }
        }
        Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) }

        component Line: Row {
            id: ln
            property string key
            property string sub
            property string value
            property color tint: Theme.fg
            spacing: 10
            Column {
                width: 112
                Text { text: ln.key; color: Theme.accent; font { family: Theme.display; pixelSize: 14; letterSpacing: 1 } }
                Text { text: ln.sub; color: Theme.faint; font { family: Theme.mono; pixelSize: 9; letterSpacing: 1 } }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: col.width - 122
                elide: Text.ElideRight
                text: ln.value
                color: ln.tint
                font { family: Theme.mono; pixelSize: 13 }
            }
        }

        Line {
            key: "NETWORK"; sub: "LAN / WAN"
            value: desk.online ? "● ONLINE   " + Sys.net : "● OFFLINE"
            tint: desk.online ? "#7FBF8E" : Theme.launch
        }
        Line {
            key: "TAILNET"; sub: "TAILSCALE"
            value: Sys.tailnet !== "" ? "● " + Sys.tailnet : "○ DISCONNECTED  (tailscale up)"
            tint: Sys.tailnet !== "" ? "#7FBF8E" : Theme.faint
        }
        Line { key: "HOST"; sub: "NODE / USER"; value: Sys.host + "  /  " + Sys.user }
        Line { key: "KERNEL"; sub: "LINUX"; value: Sys.kernel }
        Line { key: "UPTIME"; sub: "SINCE BOOT"; value: Sys.uptime }
        Line {
            visible: Audio.volume >= 0
            key: "AUDIO"; sub: "OUTPUT"
            value: Audio.muted ? "MUTED" : Audio.volume + "%"
        }
        Line {
            visible: UPower.displayDevice.isLaptopBattery
            key: "POWER"; sub: "BATTERY"
            value: Math.round(UPower.displayDevice.percentage * 100) + "%" + (UPower.onBattery ? "" : "  (AC)")
        }
        Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) }
        Text {
            text: "THEME " + Theme.label + "   ·   " + (Theme.t.core?.mode === "map" ? "SUPER+T  ·  CORE VIEW: SEAL / MAP" : "CLICK SEAL  ·  SYSTEM MONITOR")
            color: Theme.faint
            font { family: Theme.mono; pixelSize: 11 }
        }
    }
}
