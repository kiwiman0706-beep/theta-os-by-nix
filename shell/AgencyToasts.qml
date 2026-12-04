import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// 右下（下のバーのすぐ上）に出る通知。今いる画面にだけ出す。
// 触れている間は消えない。× で引っ込める（ベルの一覧には残る）
PanelWindow {
    id: win
    readonly property bool here: {
        const f = Hyprland.focusedMonitor?.name ?? "";
        return f === "" ? screen === Quickshell.screens[0] : screen?.name === f;
    }
    visible: here && Notes.popups.length > 0
    anchors { bottom: true; right: true }
    margins { bottom: 8; right: 12 }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: 380
    implicitHeight: Math.max(1, stack.implicitHeight)
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "theta-toast"
    mask: Region { item: stack }

    Column {
        id: stack
        width: parent.width
        spacing: 8
        Repeater {
            model: Notes.popups
            delegate: NoteCard {
                id: t
                required property int modelData
                width: stack.width
                note: Notes.find(modelData) ?? ({ key: modelData, app: "", icon: "", image: "", summary: "", body: "", time: 0, urgency: 1, actions: [] })
                popup: true
                onCloseClicked: Notes.hide(modelData)
                Timer {
                    // 相手の指定した時間（無ければ 6 秒）。緊急のものは自分で閉じるまで出しておく
                    interval: (t.note.timeout ?? -1) > 0 ? t.note.timeout : 6000
                    running: t.note.urgency !== 2 && !t.containsMouse
                    onTriggered: Notes.hide(t.modelData)
                }
            }
        }
    }
}
