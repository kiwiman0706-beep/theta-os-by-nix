import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// SECURED の通知の受け口。ほかのテーマでは mako が受け取る（theta-theme が切り替える）
Scope {
    NotificationServer {
        keepOnReload: false
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: true
        persistenceSupported: true
        onNotification: n => Notes.add(n)
    }
}
