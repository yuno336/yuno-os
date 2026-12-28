// Separate tray flyouts in Windows 10. The grouped panel remains available
// for the other look and for installations without a clock.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.yuno.shell

PlasmoidItem {
    id: root

    // the pill is the applet's only face: Plasma never builds a compact
    // representation for an applet that has no full one, so the pill is the
    // full representation and the panel is a window of its own
    preferredRepresentation: fullRepresentation
    activationTogglesExpanded: false
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.status: trayWindow.visible || panelWindow.visible ? PlasmaCore.Types.RequiresAttentionStatus : PlasmaCore.Types.ActiveStatus
    // set up in Yuno Settings, never in a Plasma dialog
    Plasmoid.hasConfigurationInterface: false
    Component.onCompleted: Plasmoid.removeInternalAction("alternatives")
    toolTipMainText: ""
    toolTipSubText: ""

    readonly property var screenRect: Plasmoid.containment ? Plasmoid.containment.screenGeometry : Qt.rect(0, 0, 1280, 800)
    // the screen edge the panel is on
    readonly property string edge: BarEdge.of(Plasmoid.location, ShellSettings.position)
    readonly property bool vertical: BarEdge.vertical(edge)

    Backend { id: system }

    readonly property Item panel: panelLoader.item

    function panelTop() {
        const face = root.fullRepresentationItem
        return face && face.Window.window ? face.Window.window.y : screenRect.y + screenRect.height - ShellTokens.taskbarHeight
    }
    function place() {
        if (!panel)
            return
        if (panel.actionCenter) {
            // the Action Center of the Windows 10 look: flush with the right
            // edge, from the top of the screen down to the taskbar
            panel.availableHeight = Math.max(320, panelTop() - screenRect.y)
            panelWindow.x = screenRect.x + screenRect.width - panel.width
            panelWindow.y = screenRect.y
            return
        }
        if (root.edge !== "bottom") {
            // the cards, 12 px off the bar, at the far end of the screen
            const face = root.fullRepresentationItem
            const bar = face && face.Window.window ? (root.vertical ? face.Window.window.width : face.Window.window.height)
                                                   : ShellTokens.taskbarHeight
            const m = panel.margin
            const at = BarEdge.place(root.edge, screenRect, bar, 12, frame.width - 2 * m, frame.height - 2 * m, "end", null, 12)
            panelWindow.x = at.x - m
            panelWindow.y = at.y - m
            return
        }
        panelWindow.x = screenRect.x + screenRect.width - panel.width + panel.margin - 12
        panelWindow.y = Math.max(screenRect.y, panelTop() - 12 - frame.height + panel.margin)
    }
    function open() {
        panelLoader.active = true
        panel.shown = true
        place()
        panelWindow.visible = true
        panelWindow.requestActivate()
    }
    function close() {
        if (panelWindow.visible && panel)
            panel.shown = false
    }
    function toggle() {
        if (panelWindow.visible)
            close()
        else
            open()
    }

    function showTray(page) {
        if (!page) {
            toggle()
            return
        }
        if (trayWindow.visible && trayLoader.page === page) {
            trayWindow.hide()
            return
        }
        trayLoader.page = page
        trayLoader.source = page === "volume" ? "SoundFlyout.qml"
                          : page === "battery" ? "BatteryFlyout.qml" : "NetworkFlyout.qml"
        if (!trayLoader.item) return
        trayWindow.place()
        trayWindow.show()
        trayWindow.requestActivate()
    }

    PlasmaCore.Dialog {
        id: trayWindow
        location: PlasmaCore.Types.Floating
        type: PlasmaCore.Dialog.AppletPopup
        backgroundHints: PlasmaCore.Dialog.NoBackground
        hideOnWindowDeactivate: true
        visible: false
        function place() {
            const face = root.fullRepresentationItem
            const bar = face && face.Window.window
            const thickness = bar ? (root.vertical ? bar.width : bar.height) : 40
            if (!trayLoader.item) return
            const nextW = trayLoader.item.implicitWidth
            const nextH = trayLoader.item.implicitHeight
            const at = BarEdge.place(root.edge, root.screenRect, thickness, 0, nextW, nextH, "end", null, 0)
            if (x !== at.x) x = at.x
            if (y !== at.y) y = at.y
            if (width !== nextW) width = nextW
            if (height !== nextH) height = nextH
        }
        onVisibleChanged: {
            if (!visible && trayLoader.page === "volume" && trayLoader.item)
                trayLoader.item.choosing = false
            else if (!visible)
                trayLoader.source = ""
        }
        mainItem: Loader {
            id: trayLoader
            property string page
            property var systemBackend: system
            property int room: root.screenRect.height - 40
            focus: true
            Keys.onEscapePressed: trayWindow.hide()
            Connections {
                target: trayLoader.item
                function onImplicitHeightChanged() { if (trayWindow.visible) trayWindow.place() }
            }
        }
    }

    GlobalShortcut {
        name: "yuno-quick-settings"
        text: i18nd("yuno_shell_quicksettings", "Open quick settings")
        sequence: "Meta+A"
        onActivated: {
            if (ShellSettings.windows10 && Plasmoid.containment) {
                for (const applet of Plasmoid.containment.applets) {
                    if (applet && applet.pluginName === "org.yuno.clock") {
                        applet.activated()
                        return
                    }
                }
            }
            root.toggle()
        }
    }
    Connections {
        target: Plasmoid
        function onActivated() { if (ShellSettings.windows10) root.showTray("network"); else root.toggle() }
    }

    PlasmaCore.Dialog {
        id: panelWindow
        location: PlasmaCore.Types.Floating
        type: PlasmaCore.Dialog.AppletPopup
        backgroundHints: PlasmaCore.Dialog.NoBackground
        hideOnWindowDeactivate: true
        visible: false
        onVisibleChanged: {
            if (!visible && root.panel)
                root.panel.shown = false
        }

        mainItem: PanelFrame {
            id: frame
            panel: panelLoader.item
            focus: true
            // only a new tallest page (edit mode, a player showing up)
            // resizes the window; a page change does not
            onHeightChanged: if (panelWindow.visible) root.place()
            onOutsideClicked: root.close()

            Loader {
                id: panelLoader
                // against the bar's side of the window: the tallest page grows away from it
                // the Action Center (Windows 10 look) fills its window: from the top
                y: root.edge === "top" || (root.panel && root.panel.actionCenter) ? 0 : frame.height - height
                // without focus the panel never gets the keys of its
                // window, and Esc does not close it
                focus: true
                active: false
                sourceComponent: QuickPanel {
                    actionCenter: false // The clock owns grouped history in Windows 10.
                    backend: system
                    edge: root.edge
                    availableHeight: Math.max(320, root.panelTop() - root.screenRect.y)
                    onRequestClose: root.close()
                    onClosed: panelWindow.visible = false
                    onOpenSettings: page => Launcher.openSettings(page)
                    onLaunch: desktopId => Launcher.launch(desktopId)
                }
            }
        }
    }

    // right-click on the pill: the settings behind its three glyphs
    Loader {
        id: pillMenuLoader
        active: false
        sourceComponent: PanelMenu {
            YunoMenuItem {
                text: i18nd("yuno_shell_quicksettings", "Network and internet settings")
                icon.name: "network-wired-symbolic"
                onTriggered: Launcher.openSettings("network")
            }
            YunoMenuItem {
                text: i18nd("yuno_shell_quicksettings", "Sound settings")
                icon.name: "audio-volume-high-symbolic"
                onTriggered: Launcher.openSettings("system/sound")
            }
            YunoMenuItem {
                text: i18nd("yuno_shell_quicksettings", "Power and battery settings")
                icon.name: "battery-080-symbolic"
                onTriggered: Launcher.openSettings("system/power")
            }
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: root.vertical ? 0 : pill.implicitWidth
        Layout.preferredWidth: root.vertical ? -1 : pill.implicitWidth
        Layout.fillHeight: !root.vertical
        Layout.minimumHeight: root.vertical ? pill.implicitHeight : 0
        Layout.preferredHeight: root.vertical ? pill.implicitHeight : -1
        Layout.fillWidth: root.vertical
        implicitWidth: pill.implicitWidth
        implicitHeight: pill.implicitHeight

        QuickPill {
            id: pill
            vertical: root.vertical
            anchors.centerIn: parent
            backend: system
            selected: panelWindow.visible
            current: trayWindow.visible ? trayLoader.page : ""
            onClicked: page => root.showTray(page)

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: {
                    pillMenuLoader.active = true
                    pillMenuLoader.item.open(pill, pill.width / 2)
                }
            }
        }
    }
}
