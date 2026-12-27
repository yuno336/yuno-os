import QtQuick
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import "quicklogic.js" as Logic

Rectangle {
    id: sound
    readonly property var backend: systemBackend
    readonly property var output: backend.outputs.find(o => o.active)
    property bool choosing: false
    readonly property int listHeight: choosing ? Math.min(240, backend.outputs.length * 40) : 0
    implicitWidth: 360
    implicitHeight: 100 + listHeight
    color: "#1F1F1F"
    FlatButton {
        width: parent.width
        height: 44
        fill: "#4B4B4B"
        alignment: Text.AlignLeft
        leftPadding: 12
        rightPadding: 36
        text: sound.choosing ? qsTr("Select playback device")
            : sound.output ? sound.output.name : qsTr("Sound output")
        onClicked: sound.choosing = !sound.choosing
        Kirigami.Icon {
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            width: 16
            height: 16
            source: sound.choosing ? "go-down-symbolic" : "go-up-symbolic"
            isMask: true
            color: "white"
        }
    }
    ListView {
        id: devices
        y: 44
        width: parent.width
        height: sound.listHeight
        visible: sound.choosing && sound.listHeight > 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: sound.backend.outputs
        Controls.ScrollBar.vertical: Controls.ScrollBar {}
        delegate: FlatButton {
            required property var modelData
            required property int index
            width: devices.width - 12
            height: 40
            alignment: Text.AlignLeft
            leftPadding: 12
            text: modelData.name
            fill: modelData.active ? "#0063B1" : hovered ? "#353535" : "transparent"
            onClicked: {
                sound.backend.setOutput(index)
                sound.choosing = false
            }
        }
    }
    Row {
        y: 44 + sound.listHeight
        height: 56
        enabled: !sound.choosing && sound.backend.volumeAvailable
        opacity: enabled ? 1 : 0.3
        FlatButton {
            width: 64
            height: 56
            fill: "transparent"
            Accessible.name: sound.backend.muted ? qsTr("Unmute") : qsTr("Mute")
            onClicked: sound.backend.toggleMute()
            Kirigami.Icon {
                anchors.centerIn: parent
                width: 24
                height: 24
                source: Logic.volumeIcon(sound.backend.volume, sound.backend.muted)
                isMask: true
                color: "white"
            }
        }
        FlatSlider {
            width: 232
            anchors.verticalCenter: parent.verticalCenter
            value: sound.backend.volume
            Accessible.name: qsTr("Volume")
            onMoved: sound.backend.setVolume(Math.round(value))
            onPressedChanged: if (pressed) sound.backend.holdVolume(); else sound.backend.releaseVolume()
        }
        Text {
            width: 64
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: sound.backend.volume
            font.pixelSize: 24
            color: "white"
        }
    }
}
