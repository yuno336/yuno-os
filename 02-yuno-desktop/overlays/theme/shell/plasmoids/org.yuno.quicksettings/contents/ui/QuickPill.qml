// The classic tray has independent buttons. Keep the grouped face for other looks.
import QtQuick
import org.kde.kirigami as Kirigami
import org.yuno.shell

import "quicklogic.js" as Logic

Item {
    id: pill

    property QtObject backend
    // on a taskbar on a side of the screen the glyphs are stacked
    property bool vertical: ShellTokens.barVertical

    readonly property string volumeIcon: Logic.volumeIcon(backend ? backend.volume : 0, backend ? backend.muted : true)
    readonly property string batteryIcon: backend ? Logic.batteryIcon(backend.batteryPercent, backend.charging) : ""

    property bool selected: false
    property string current: ""
    signal clicked(string page)
    implicitWidth: ShellSettings.windows10 ? tray.implicitWidth : vertical ? ShellTokens.buttonSize : glyphs.implicitWidth + 2 * 8
    implicitHeight: ShellSettings.windows10 ? tray.implicitHeight : vertical ? glyphs.implicitHeight + 2 * 8 : ShellTokens.buttonSize

    Rectangle { anchors.fill: parent; visible: tray.visible; color: "#101010" }
    Grid {
        id: tray
        visible: ShellSettings.windows10
        columns: pill.vertical ? 1 : 3
        Repeater {
            model: ShellSettings.windows10 ? ["battery", "network", "volume"] : []
            PanelButton {
                id: button
                required property string modelData
                readonly property var system: pill.backend
                visible: modelData !== "battery" || (!!system && system.hasBattery)
                width: 32
                height: 40
                selected: pill.current === modelData
                toolTipText: !system || selected ? "" : modelData === "battery" ? system.batteryPercent + "%"
                    : modelData === "network" ? system.networkText
                    : system.muted ? qsTr("Muted") : qsTr("Volume: %1%").arg(system.volume)
                Accessible.name: modelData
                onClicked: pill.clicked(modelData)
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    isMask: true
                    color: "white"
                    source: !pill.backend ? "" : button.modelData === "battery" ? pill.batteryIcon
                          : button.modelData === "volume" ? pill.volumeIcon : pill.backend.networkIcon
                }
                WheelHandler {
                    enabled: button.modelData === "volume" && !!pill.backend && pill.backend.volumeAvailable
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    property real remainder: 0
                    onWheel: event => {
                        remainder += event.angleDelta.y / 60
                        const step = Math.trunc(remainder)
                        remainder -= step
                        if (step) pill.backend.setVolume(Math.max(0, Math.min(100, pill.backend.volume + step)))
                    }
                }
            }
        }
    }
    PanelButton {
        visible: !tray.visible
        anchors.fill: parent
        selected: pill.selected
        property var backend: pill.backend
        onClicked: pill.clicked("")
        // no tooltip over the open panel
        toolTipText: backend && !selected ? Logic.joinLines([
            backend.networkText,
            backend.volumeAvailable ? (backend.muted ? i18nd("yuno_shell_quicksettings", "Sound off")
                                                     : i18nd("yuno_shell_quicksettings", "Volume: %1%", backend.volume)) : "",
            backend.hasBattery ? i18nd("yuno_shell_quicksettings", "Battery: %1%", backend.batteryPercent) : "",
        ]) : ""
        Accessible.name: i18nd("yuno_shell_quicksettings", "Quick settings")
        Accessible.description: toolTipText

        Grid {
            id: glyphs
            anchors.centerIn: parent
            // one column on a side, else one row (never both set, so no step between)
            columns: pill.vertical ? 1 : 100
            spacing: 8

            Kirigami.Icon {
                objectName: "networkGlyph"
                width: 16
                height: 16
                source: pill.backend ? pill.backend.networkIcon : ""
                color: ShellTokens.taskbarText
                isMask: true
            }
            Kirigami.Icon {
                objectName: "volumeGlyph"
                width: 16
                height: 16
                visible: pill.backend && pill.backend.volumeAvailable
                source: pill.volumeIcon
                color: ShellTokens.taskbarText
                isMask: true
            }
            Kirigami.Icon {
                objectName: "batteryGlyph"
                width: 16
                height: 16
                visible: pill.backend && pill.backend.hasBattery
                source: pill.batteryIcon
                color: ShellTokens.taskbarText
                isMask: true
            }
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                if (pill.backend && pill.backend.volumeAvailable)
                    pill.backend.setVolume(Logic.wheelVolume(pill.backend.volume, event.angleDelta.y))
            }
        }
    }
}
