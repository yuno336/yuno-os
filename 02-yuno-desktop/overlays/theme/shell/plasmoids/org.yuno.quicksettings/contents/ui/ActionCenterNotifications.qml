// The clock supplies its grouped history and the original interactive card delegate.
import QtQuick
import QtQuick.Controls as QQC2
import org.yuno.ui
import org.yuno.shell

Item {
    id: area
    objectName: "actionCenterNotifications"

    signal openSettings(string page)

    property bool expanded: false
    property var historyModel: null
    property var historyController: null
    property Component historyDelegate: null
    Backend { id: controls; watchVpn: area.expanded }
    Rectangle { anchors.fill: parent; color: ShellTokens.acrylicSolid }

    FlatButton {
        id: manage
        anchors { top: parent.top; right: parent.right; margins: 12 }
        link: true
        text: i18nd("yuno_shell_quicksettings", "Manage notifications")
        onClicked: area.openSettings("system/notifications")
    }
    ListView {
        id: list
        anchors { left: parent.left; right: parent.right; top: manage.bottom; bottom: expand.top
                  topMargin: 8; bottomMargin: 8; leftMargin: 16; rightMargin: 16 }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: historyModel
        delegate: historyDelegate
        QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
    }
    Text {
        objectName: "noNotifications"
        visible: list.count === 0
        anchors.centerIn: list
        text: i18nd("yuno_shell_quicksettings", "No new notifications")
        font: Tokens.body
        color: ShellTokens.textSecondary
    }
    FlatButton {
        id: expand
        anchors { left: list.left; bottom: tiles.top; bottomMargin: 8 }
        link: true
        text: area.expanded ? qsTr("Collapse") : qsTr("Expand")
        onClicked: area.expanded = !area.expanded
    }
    FlatButton {
        objectName: "clearAllNotifications"
        anchors { right: list.right; bottom: expand.bottom }
        enabled: list.count > 0
        link: true
        text: qsTr("Clear all notifications")
        onClicked: if (area.historyController) area.historyController.clearAll()
    }
    ActionTiles {
        id: tiles
        anchors { left: list.left; right: list.right; bottom: parent.bottom; bottomMargin: 4 }
        expanded: area.expanded
        backend: controls
    }
}
