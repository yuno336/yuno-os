// Yuno OS - Minimal Plasma 6 QML scaffold (strictly QML, no KDE/Qt C++ patches).
// Keeps heavy secondary UI unloaded until explicitly requested via Loader active: false.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    preferredRepresentation: compactRepresentation

    compactRepresentation: PlasmaComponents.ToolButton {
        icon.name: "yuno-logo"
        text: i18n("Yuno")
        display: PlasmaComponents.AbstractButton.IconOnly
        PlasmaComponents.ToolTip.text: i18n("Yuno OS Gaming & System Controls")
        PlasmaComponents.ToolTip.visible: hovered
        onClicked: root.expanded = !root.expanded
    }

    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: Kirigami.Units.gridUnit * 13

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents.Button {
                Layout.fillWidth: true
                icon.name: "applications-games"
                text: lazyPanelLoader.active ? i18n("Hide Yuno Gaming Panel") : i18n("Open Yuno Gaming Panel")
                onClicked: lazyPanelLoader.active = !lazyPanelLoader.active
            }

            // Heavy panel content stays unloaded at startup to minimize RAM usage.
            Loader {
                id: lazyPanelLoader
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: false
                asynchronous: true
                source: Qt.resolvedUrl("LazyPanel.qml")
            }
        }
    }
}
