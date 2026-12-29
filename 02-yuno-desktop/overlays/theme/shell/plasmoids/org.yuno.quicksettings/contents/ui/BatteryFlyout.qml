import QtQuick
import org.kde.kirigami as Kirigami
import org.yuno.shell
import "quicklogic.js" as Logic

Rectangle {
    id: power
    readonly property var backend: systemBackend
    readonly property int minutes: Math.floor(backend.remainingMs / 60000)
    readonly property var labels: [qsTr("Best battery life"), qsTr("Better battery"), qsTr("Better performance"), qsTr("Best performance")]
    implicitWidth: 360
    implicitHeight: 256
    color: ShellTokens.acrylicSolid
    Row {
        x: 12
        y: 10
        spacing: 12
        Kirigami.Icon {
            width: 52
            height: 52
            isMask: true
            color: ShellTokens.text
            source: Logic.batteryIcon(power.backend.batteryPercent, power.backend.charging)
        }
        Text {
            text: qsTr("%1%").arg(power.backend.batteryPercent)
            color: ShellTokens.text
            font.pixelSize: 44
            font.weight: Font.Light
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            color: ShellTokens.textSecondary
            text: power.backend.batteryPercent >= 100 ? qsTr("Fully charged")
                : power.backend.charging ? qsTr("Charging")
                : power.backend.pluggedIn ? qsTr("Plugged in")
                : power.minutes > 0 ? qsTr("%1 h %2 min left").arg(Math.floor(power.minutes / 60)).arg(power.minutes % 60)
                : qsTr("On battery")
        }
    }
    Text {
        x: 12
        y: 88
        color: ShellTokens.text
        text: (power.backend.pluggedIn ? qsTr("Power mode (plugged in): %1") : qsTr("Power mode: %1")).arg(power.labels[power.backend.powerStep])
    }
    FlatSlider {
        id: mode
        x: 12
        y: 112
        width: 336
        to: 3
        value: power.backend.powerStep
        Accessible.name: qsTr("Power mode")
        onMoved: {
            unavailable.visible = !power.backend.setPowerStep(Math.round(value))
            if (unavailable.visible) value = Qt.binding(() => power.backend.powerStep)
        }
    }
    Text { x: 12; y: 158; color: ShellTokens.textSecondary; text: power.labels[0]; font.pixelSize: 12 }
    Text { anchors.right: mode.right; y: 158; color: ShellTokens.textSecondary; text: power.labels[3]; font.pixelSize: 12 }
    Text { id: unavailable; visible: false; x: 12; y: 186; color: ShellTokens.text; text: qsTr("This profile is unavailable on this device.") }
    FlatButton {
        x: 12
        y: 216
        link: true
        text: qsTr("Battery settings")
        onClicked: Launcher.openSettings("system/power")
    }
}
