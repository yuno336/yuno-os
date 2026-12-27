import QtQuick
import QtQuick.Window
import org.yuno.shell

Window {
    id: root

    required property QtObject controller

    width: panelItem.width
    height: Screen.desktopAvailableHeight || Screen.height
    x: Screen.virtualX + Screen.width - width
    y: Screen.virtualY
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "transparent"
    title: i18nd("yuno_shell_project", "Project")

    property bool hadFocus: false
    onActiveChanged: {
        if (active)
            hadFocus = true
        else if (hadFocus)
            panelItem.shown = false
    }

    ProjectPanel {
        id: panelItem
        height: root.height
        controller: root.controller
        focus: true
        onRequestClose: shown = false
        onClosed: root.controller.quit()
        onOpenDisplaySettings: Launcher.openSettings("system/display")
    }
}
