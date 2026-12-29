import QtQuick
import "winglyphs.js" as WinGlyphs
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.yuno.shell
import org.yuno.ui
import "quicklogic.js" as Logic

Grid {
    id: tiles
    required property var backend
    property bool networkOnly: false
    property bool expanded: false
    columns: 4
    spacing: 4
    readonly property var wifi: [qsTr("Wi-Fi"), WinGlyphs.wifi(100), backend.wifiAvailable && backend.wifiOn, backend.wifiAvailable, () => backend.setWifi(!backend.wifiOn)]
    readonly property var flight: [qsTr("Airplane mode"), Logic.tileIcon("airplane"), backend.airplaneOn, backend.airplaneAvailable, () => backend.setAirplane(!backend.airplaneOn)]
    readonly property var hotspot: [qsTr("Mobile hotspot"), Logic.tileIcon("hotspot"), backend.hotspotOn, backend.hotspotAvailable && !backend.airplaneOn, () => backend.toggleHotspot()]
    readonly property var actions: [
        [qsTr("Location"), "mark-location-symbolic", false, true, () => Launcher.openSettings("privacy/location")],
        [qsTr("Battery saver"), Logic.tileIcon("energysaver"), backend.energyOn, backend.energyAvailable && backend.hasBattery, () => backend.setEnergySaver(!backend.energyOn)],
        [qsTr("Bluetooth"), Logic.tileIcon("bluetooth"), backend.bluetoothOn, backend.bluetoothAvailable, () => backend.setBluetooth(!backend.bluetoothOn)],
        [qsTr("Night light"), Logic.tileIcon("nightlight"), backend.nightOn, true, () => {
            if (!backend.toggleNight()) Launcher.openSettings(Logic.settingsPage("nightlight"))
        }],
        wifi, flight,
        [qsTr("Project"), Logic.tileIcon("project"), false, true, () => Launcher.launch("org.yuno.project.desktop") || Launcher.openSettings("system/display")],
        hotspot,
        [qsTr("Focus assist"), "notifications-disabled-symbolic", backend.dndOn, true, () => backend.toggleDnd()],
        [qsTr("VPN"), "network-vpn-symbolic", backend.vpnOn, true, () => Launcher.openSettings(Logic.settingsPage("vpn"))],
        [qsTr("Sound"), WinGlyphs.volume(100, false), false, true, () => Launcher.openSettings("system/sound")],
        [qsTr("All settings"), "configure", false, true, () => Launcher.openSettings("")]
    ]
    Repeater {
        model: tiles.networkOnly ? [tiles.wifi, tiles.flight, tiles.hotspot] : tiles.actions.slice(0, tiles.expanded ? 12 : 4)
        Controls.AbstractButton {
            id: tile
            required property var modelData
            width: Math.floor((tiles.width - 12) / 4)
            height: 64
            readonly property color foreground: modelData[2] ? ShellTokens.textOnAccent
                : enabled ? ShellTokens.text : ShellTokens.textSecondary
            enabled: modelData[3]
            hoverEnabled: true
            Accessible.name: modelData[0]
            onClicked: modelData[4]()
            background: Rectangle {
                color: tile.modelData[2] ? ShellTokens.accent
                    : tile.hovered ? Tokens.mix(Tokens.fillSubtleSelectedSolid, ShellTokens.text, 0.08)
                    : Tokens.fillSubtleSelectedSolid
                border.width: tile.visualFocus || tile.hovered ? 1 : 0
                border.color: tile.foreground
            }
            Kirigami.Icon {
                x: 5
                y: 7
                width: 16
                height: 16
                isMask: true
                color: tile.foreground
                source: tile.modelData[1]
            }
            Text {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 4 }
                text: tile.modelData[0]
                wrapMode: Text.WordWrap
                font.pixelSize: 12
                color: tile.foreground
            }
        }
    }
}
