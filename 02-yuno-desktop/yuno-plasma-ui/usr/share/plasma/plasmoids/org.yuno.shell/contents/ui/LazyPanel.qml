// Yuno OS - Lazy-loaded Gaming & Quick Control Panel (QML only, zero C++ patches).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

Item {
    id: panelRoot

    property bool dgpuHint: true
    property bool hudEnabled: false

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            executable.disconnectSource(sourceName)
        }
        function exec(cmd) {
            executable.connectSource(cmd)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Heading {
            level: 4
            text: i18n("Yuno OS • Gaming & Optimus")
        }

        PlasmaComponents.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            opacity: 0.78
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            text: i18n("CachyOS BORE + Raye Night • iGPU primary / GTX 1650 PRIME offload")
        }

        PlasmaComponents.CheckBox {
            text: i18n("Enable MangoHud on quick-launched games")
            checked: panelRoot.hudEnabled
            onToggled: panelRoot.hudEnabled = checked
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents.Button {
                Layout.fillWidth: true
                icon.name: "steam"
                text: i18n("Steam (dGPU)")
                onClicked: {
                    var hud = panelRoot.hudEnabled ? "YUNO_HUD=1 " : ""
                    executable.exec(hud + "yuno-game-launch steam")
                }
            }

            PlasmaComponents.Button {
                Layout.fillWidth: true
                icon.name: "applications-games"
                text: i18n("Lutris (dGPU)")
                onClicked: {
                    var hud = panelRoot.hudEnabled ? "YUNO_HUD=1 " : ""
                    executable.exec(hud + "yuno-game-launch lutris")
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents.Button {
                Layout.fillWidth: true
                icon.name: "utilities-terminal"
                text: i18n("Konsole")
                onClicked: executable.exec("konsole")
            }

            PlasmaComponents.Button {
                Layout.fillWidth: true
                icon.name: "preferences-system"
                text: i18n("Settings")
                onClicked: executable.exec("systemsettings")
            }
        }
    }
}
