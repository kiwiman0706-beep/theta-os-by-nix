import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower

// SECURED の上のバー。飾りの文字は置かず、どの部分も押せば役に立つものにする。
//   左　：THETA の銘板 … システムメニュー（ロック・ログアウト・再起動・電源・テーマ）。右クリックでテーマ一覧
//   中央：出っ張り … 検索。クリックか Super+Space で、下へ伸びて結果が出る
//   右　：状態・常駐アプリ（トレイ）・時計 … ふだんは要点だけ。クリックで詳細
PanelWindow {
    id: bar
    anchors { top: true; left: true; right: true }
    implicitHeight: 58
    exclusiveZone: 50
    color: "transparent"
    WlrLayershell.namespace: "theta-bar"

    readonly property color gold: Theme.accent
    readonly property color goldDim: Qt.rgba(gold.r, gold.g, gold.b, 0.45)
    readonly property real x0: (width - Ui.tabW) / 2
    Binding { target: Ui; property: "narrow"; value: bar.width > 0 && bar.width < 1600 }

    // 帯の地（上は濃く、下へ薄く）
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: Ui.band
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.005, 0.015, 0.045, Theme.a(0.98)) }
            GradientStop { position: 1; color: Qt.rgba(0.015, 0.035, 0.09, Theme.a(0.96)) }
        }
    }

    // 中央の出っ張りと、その両側に伸びる金の線
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Qt.rgba(0.015, 0.035, 0.09, Theme.a(0.98))
            strokeColor: bar.gold
            strokeWidth: 1.5
            startX: 0; startY: Ui.band
            PathLine { x: bar.x0 - Ui.slope; y: Ui.band }
            PathLine { x: bar.x0; y: Ui.tabH }
            PathLine { x: bar.x0 + Ui.tabW; y: Ui.tabH }
            PathLine { x: bar.x0 + Ui.tabW + Ui.slope; y: Ui.band }
            PathLine { x: bar.width; y: Ui.band }
        }
        // 金の線のすぐ内側に、バーガンディの縁（ホテルの絨毯の縁取りのように。出っ張りにも沿う）
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.trim
            strokeWidth: 2
            startX: 0; startY: Ui.band - 4
            PathLine { x: bar.x0 - Ui.slope - 1.5; y: Ui.band - 4 }
            PathLine { x: bar.x0 - 1.5; y: Ui.tabH - 4 }
            PathLine { x: bar.x0 + Ui.tabW + 1.5; y: Ui.tabH - 4 }
            PathLine { x: bar.x0 + Ui.tabW + Ui.slope + 1.5; y: Ui.band - 4 }
            PathLine { x: bar.width; y: Ui.band - 4 }
        }
    }

    // ── 中央：検索の入口
    MouseArea {
        id: searchHit
        x: bar.x0; y: 6; width: Ui.tabW; height: Ui.tabH - 10
        hoverEnabled: true
        visible: !Ui.isOpen("search", bar.screen)
        onClicked: Ui.toggle("search", bar.screen)
        readonly property color tint: containsMouse ? bar.gold : bar.goldDim
        Row {
            anchors { left: parent.left; leftMargin: 26; verticalCenter: parent.verticalCenter }
            spacing: 12
            Text { text: "󰍉"; color: searchHit.tint; font { family: "JetBrainsMono Nerd Font"; pixelSize: 20 } anchors.verticalCenter: parent.verticalCenter }
            Text { text: "SEARCH"; color: searchHit.tint; font { family: Theme.display; pixelSize: 20; letterSpacing: 3 } anchors.verticalCenter: parent.verticalCenter }
        }
        Text {
            anchors { right: parent.right; rightMargin: 26; verticalCenter: parent.verticalCenter }
            visible: !Ui.narrow
            text: "SUPER + SPACE"
            color: Theme.faint
            font { family: Theme.mono; pixelSize: 11; letterSpacing: 1 }
        }
    }

    // ── 左：THETA の銘板（システムメニュー）
    MouseArea {
        id: plate
        anchors { left: parent.left; leftMargin: 8; top: parent.top; topMargin: 5 }
        width: plateRow.width + 34; height: 36
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) Ui.run(["theta-theme", "menu"]);
            else Ui.toggle("menu", bar.screen);
        }
        Chamfer {
            anchors.fill: parent; cut: 9; double: true
            fill: parent.containsMouse || Ui.isOpen("menu", bar.screen) ? Qt.rgba(0.85, 0.7, 0.35, 0.14) : Qt.rgba(0.03, 0.08, 0.2, Theme.a(0.9))
        }
        Row {
            id: plateRow
            anchors.centerIn: parent
            spacing: 8
            Text { text: "THETA"; color: bar.gold; font { family: Theme.display; pixelSize: 24; letterSpacing: 2 } anchors.verticalCenter: parent.verticalCenter }
        }
    }

    // ── 録画中（Super+Shift+R の theta-record）：赤い ● と経った時間。押すと止める
    property int recStart: 0
    property int now: 0
    FileView {
        id: recFile
        path: (Quickshell.env("XDG_RUNTIME_DIR") ?? "/tmp") + "/theta-record"
        printErrors: false
        onLoaded: bar.recStart = parseInt(text()) || 0
        onLoadFailed: bar.recStart = 0
    }
    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: { recFile.reload(); bar.now = Math.floor(Date.now() / 1000); }
    }
    MouseArea {
        id: recPlate
        visible: bar.recStart > 0
        anchors { right: statusPlate.left; rightMargin: 10; verticalCenter: statusPlate.verticalCenter }
        width: recRow.implicitWidth + 24; height: 28
        hoverEnabled: true
        onClicked: Quickshell.execDetached(["theta-record"])
        Chamfer {
            anchors.fill: parent; cut: 7
            fill: recPlate.containsMouse ? Qt.rgba(0.88, 0.25, 0.25, 0.25) : Qt.rgba(0.03, 0.08, 0.2, Theme.a(0.9))
            stroke: "#E05050"; strokeWidth: 1
        }
        Row {
            id: recRow
            anchors.centerIn: parent
            spacing: 7
            Rectangle {
                width: 9; height: 9; radius: 5; color: "#E05050"
                anchors.verticalCenter: parent.verticalCenter
                SequentialAnimation on opacity { running: recPlate.visible; loops: Animation.Infinite
                    NumberAnimation { to: 0.25; duration: 700 } NumberAnimation { to: 1; duration: 700 } }
            }
            Text {
                readonly property int sec: Math.max(0, bar.now - bar.recStart)
                text: recPlate.containsMouse ? "STOP" : "REC " + String(Math.floor(sec / 60)).padStart(2, "0") + ":" + String(sec % 60).padStart(2, "0")
                color: Theme.fg
                font { family: Theme.mono; pixelSize: 12; letterSpacing: 1 }
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // ── 右：状態と時計
    MouseArea {
        id: statusPlate
        anchors { right: parent.right; rightMargin: 8; top: parent.top; topMargin: 5 }
        width: rightRow.width + 32; height: 36
        hoverEnabled: true
        onClicked: Ui.toggle("status", bar.screen)
        Chamfer {
            anchors.fill: parent; cut: 9; double: true
            fill: parent.containsMouse || Ui.isOpen("status", bar.screen) ? Qt.rgba(0.85, 0.7, 0.35, 0.14) : Qt.rgba(0.03, 0.08, 0.2, Theme.a(0.9))
        }

        component Meter: Row {
            id: m
            property string label
            property real value
            spacing: 5
            anchors.verticalCenter: parent.verticalCenter
            Text { text: m.label; color: m.value > 0.85 ? Theme.launch : Theme.muted; font { family: Theme.mono; pixelSize: 11; letterSpacing: 1 } anchors.verticalCenter: parent.verticalCenter }
            Item {
                width: 34; height: 5
                anchors.verticalCenter: parent.verticalCenter
                Rectangle { anchors.fill: parent; color: Qt.rgba(1, 1, 1, 0.08) }
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, m.value)); height: parent.height
                    color: m.value > 0.85 ? Theme.launch : Theme.accent2
                    Behavior on width { NumberAnimation { duration: 400 } }
                }
            }
        }
        component Dot: Row {
            id: d
            property string label
            property bool on
            spacing: 4
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                width: 7; height: 7; radius: 4
                anchors.verticalCenter: parent.verticalCenter
                color: d.on ? "#7FBF8E" : "transparent"
                border { width: 1; color: d.on ? "#7FBF8E" : Theme.faint }
            }
            Text { text: d.label; color: d.on ? Theme.muted : Theme.faint; font { family: Theme.mono; pixelSize: 11; letterSpacing: 1 } anchors.verticalCenter: parent.verticalCenter }
        }

        Row {
            id: rightRow
            anchors.centerIn: parent
            spacing: 14
            Meter { label: "CPU"; value: Sys.cpu / 100 }
            Meter { label: "MEM"; value: Sys.mem / 100 }
            // 狭い画面では、つながり具合と日付は詳細（押すと開く）だけに出す
            Dot { visible: !Ui.narrow; label: "NET"; on: Sys.net !== "" }
            Dot { visible: !Ui.narrow; label: "VPN"; on: Sys.tailnet !== "" }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: Audio.volume >= 0
                text: (Audio.muted ? "󰝟 " : "󰕾 ") + Audio.volume
                color: Audio.muted ? Theme.faint : Theme.fg
                font { family: "JetBrainsMono Nerd Font"; pixelSize: 13 }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Audio.toggleMute()
                    onWheel: w => Audio.step(w.angleDelta.y > 0 ? 0.05 : -0.05)
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: UPower.displayDevice.isLaptopBattery
                text: (UPower.onBattery ? "󰁹 " : "󰂄 ") + Math.round(UPower.displayDevice.percentage * 100) + "%"
                color: UPower.displayDevice.percentage < 0.15 ? Theme.launch : Theme.fg
                font { family: "JetBrainsMono Nerd Font"; pixelSize: 13 }
            }
            // 常駐アプリ（入力方式・ネットワーク・Tailscale など）
            Tray { anchors.verticalCenter: parent.verticalCenter; window: bar; size: 16 }
            Rectangle { width: 1; height: 24; color: bar.goldDim; anchors.verticalCenter: parent.verticalCenter }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !Ui.narrow
                text: Qt.formatDateTime(Sys.now, "MM.dd") + " " + ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][Sys.now.getDay()]
                color: Theme.muted
                font { family: Theme.mono; pixelSize: 12; letterSpacing: 1 }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(Sys.now, "HH:mm")
                color: bar.gold
                font { family: Theme.display; pixelSize: 24; letterSpacing: 1 }
            }
        }
    }

    // ── バーから開く板
    AgencySearch { id: search; screen: bar.screen; screenName: bar.screen?.name ?? "" }
    AgencyMenu { id: menu; bar: bar; anchorItem: plate }
    AgencyStatus { id: status; bar: bar; anchorItem: statusPlate }

    // 板の外を押したら閉じる（バー自身は含めるので、同じボタンでの開け閉めがそのまま効く）
    // このバーの板（検索・メニュー・状態）のときだけ。端のタブや START は、それぞれの側が受け持つ
    // （2 つが同時に効くと、互いに相手を閉じてしまい、開いた瞬間に消える）
    HyprlandFocusGrab {
        active: ["search", "menu", "status"].includes(Ui.open) && Ui.screenName === (bar.screen?.name ?? "")
        windows: [bar, search, menu, status]
        onCleared: Ui.close()
    }
}
