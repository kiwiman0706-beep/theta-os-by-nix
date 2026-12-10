import QtQuick
import Quickshell
import Quickshell.Wayland

// デスクトップ（壁紙の上）にファイルを落とす所（SECURED）。デスクトップにアイコンは並べず、
// 落としたものは ~/Desktop に入れて、左の DESKTOP のタブを少しのあいだ開いて見せる。
// いちばん下の Background の層（地図・紋章の Bottom より下）。地図は押しても下へ通すので、ここに届く。紋章を押すのはそのまま効く
PanelWindow {
    id: dropWin
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "theta-drop"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    readonly property bool hasDesktopTab: Tabs.find("desktop") !== null

    DropArea {
        id: area
        anchors.fill: parent
        onDropped: d => {
            if (!Tabs.dropInto("~/Desktop", d)) return;
            if (dropWin.hasDesktopTab) {
                Ui.screenName = dropWin.screen?.name ?? "";
                Ui.open = "tab:desktop";       // 見せるだけ（ピン留めしない。離れると閉じる）
                peek.restart();
            }
        }
    }
    Timer { id: peek; interval: 2600; onTriggered: if (Ui.open === "tab:desktop" && !Ui.pinned) Ui.close() }

    // 持ってきている間：金の縁と「DESKTOP に置く」
    Rectangle {
        anchors { fill: parent; margins: 56 }
        visible: area.containsDrag
        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.06)
        border { width: 2; color: Theme.accent }
        radius: 4
        Text {
            anchors.centerIn: parent
            text: "󰁅  DROP TO DESKTOP"
            color: Theme.accent
            font { family: Theme.display; pixelSize: 26; letterSpacing: 4 }
        }
    }
}
