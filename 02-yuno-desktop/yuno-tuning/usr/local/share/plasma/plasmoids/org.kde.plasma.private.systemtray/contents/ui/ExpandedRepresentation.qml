pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "items" as Items

Item {
    id: popup

    property alias hiddenLayout: grid
    property alias plasmoidContainer: applets
    readonly property bool showingApplet: !!systemTrayState.activeApplet
    readonly property int appletSize: Kirigami.Units.gridUnit * 24

    implicitWidth: showingApplet ? appletSize : Math.max(1, grid.columns) * grid.cellWidth + 2
    implicitHeight: showingApplet ? appletSize : Math.max(1, Math.ceil(grid.itemCount / grid.columns)) * grid.cellHeight + 2
    Layout.minimumWidth: implicitWidth
    Layout.minimumHeight: implicitHeight
    Layout.maximumWidth: showingApplet ? Infinity : implicitWidth
    Layout.maximumHeight: showingApplet ? Infinity : implicitHeight

    Rectangle {
        anchors.fill: parent
        color: "#2B2B2B"
        radius: 0
        border.width: 1
        border.color: "#595959"
    }

    GridView {
        id: grid

        anchors.fill: parent
        anchors.margins: 1
        visible: !popup.showingApplet
        readonly property int columns: 3
        readonly property int itemCount: model ? model.count : 0
        cellWidth: 40
        cellHeight: 40
        model: root.hiddenModel
        currentIndex: -1
        keyNavigationEnabled: true
        activeFocusOnTab: true
        highlightMoveDuration: 0
        highlight: Rectangle { color: "#3E3E3E" }

        delegate: Items.ItemLoader {
            width: grid.cellWidth
            height: grid.cellHeight

            onLoaded: {
                if (!item || !item.iconContainer)
                    return
                const icon = item.iconContainer
                icon.implicitWidth = 18
                icon.implicitHeight = 18
                if (icon.parent && icon.parent.children) {
                    for (const sibling of icon.parent.children) {
                        if (sibling !== icon && "text" in sibling)
                            sibling.visible = false
                    }
                }
            }
        }

        onActiveFocusChanged: {
            if (!activeFocus)
                currentIndex = -1
            else if (currentIndex < 0 && count)
                currentIndex = 0
        }
        onVisibleChanged: {
            if (visible) {
                systemTrayState.oldVisualIndex = systemTrayState.newVisualIndex = -1
                forceActiveFocus()
            }
        }
    }

    PlasmoidPopupsContainer {
        id: applets
        anchors.fill: parent
        anchors.margins: 1
        visible: popup.showingApplet
        onVisibleChanged: if (visible) forceActiveFocus()
    }
}
