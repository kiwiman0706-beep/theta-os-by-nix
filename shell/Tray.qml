import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray

// 常駐アプリのアイコン。左クリックで開く、右クリックでメニュー。
Row {
    id: tray
    property int size: 16
    property var window
    spacing: 8

    Repeater {
        model: SystemTray.items
        delegate: MouseArea {
            required property var modelData
            width: tray.size
            height: tray.size
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.LeftButton && !modelData.onlyMenu) modelData.activate();
                else if (modelData.hasMenu) {
                    const p = mapToItem(null, 0, height);
                    modelData.display(tray.window, p.x, p.y);
                }
            }
            IconImage {
                anchors.fill: parent
                source: modelData.icon
            }
        }
    }
}
