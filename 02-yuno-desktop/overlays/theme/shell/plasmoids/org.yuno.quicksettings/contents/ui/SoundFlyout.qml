import QtQuick
import "winglyphs.js" as WinGlyphs
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.yuno.shell

Rectangle {
    id: sound
    readonly property var backend: systemBackend
    readonly property var output: backend.outputs.find(o => o.active)
    property bool choosing: false
    implicitWidth: 360
    readonly property int listHeight: choosing ? Math.min(Math.max(1, backend.outputs.length) * 40,
        Math.max(40, room - 108), 240) : 0
    implicitHeight: 100 + (choosing ? listHeight + 8 : 0)
    color: ShellTokens.acrylicSolid
    FlatButton {
        width: parent.width
        height: 44
        hoverOutline: !sound.choosing
        fill: sound.choosing ? "transparent" : hovered ? ShellTokens.selectedFill : ShellTokens.hoverFill
        alignment: Text.AlignLeft
        leftPadding: 12
        rightPadding: 36
        text: sound.choosing ? qsTr("Select playback device")
            : sound.output ? sound.output.name : qsTr("Sound output")
        enabled: sound.backend.outputs.length > 0 || sound.choosing
        onClicked: sound.choosing = !sound.choosing
        Kirigami.Icon {
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            width: 16
            height: 16
            source: sound.choosing ? "go-down-symbolic" : "go-up-symbolic"
            isMask: true
            color: ShellTokens.text
        }
    }
    ListView {
        id: devices
        y: 44
        width: parent.width
        height: sound.listHeight
        visible: sound.choosing
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: sound.backend.outputs
        Controls.ScrollBar.vertical: Controls.ScrollBar {}
        delegate: FlatButton {
            required property var modelData
            required property int index
            width: devices.width - 12
            height: 40
            hoverOutline: false
            alignment: Text.AlignLeft
            leftPadding: 12
            text: modelData.name
            accentBackground: modelData.active
            fill: accentBackground ? ShellTokens.accent : hovered ? ShellTokens.hoverFill : "transparent"
            onClicked: {
                sound.backend.setOutput(index)
                sound.choosing = false
            }
        }
    }
    Row {
        anchors.bottom: parent.bottom
        height: 56
        enabled: !sound.choosing && sound.backend.volumeAvailable
        FlatButton {
            width: 64
            height: 56
            hoverOutline: false
            fill: "transparent"
            Accessible.name: sound.backend.muted ? qsTr("Unmute") : qsTr("Mute")
            onClicked: sound.backend.toggleMute()
            Kirigami.Icon {
                anchors.centerIn: parent
                width: 24
                height: 24
                source: WinGlyphs.volume(sound.backend.volume, sound.backend.muted)
                isMask: true
                color: ShellTokens.text
            }
        }
        FlatSlider {
            width: 232
            inactive: !enabled
            anchors.verticalCenter: parent.verticalCenter
            id: volumeSlider
            // Ignore delayed sink updates while the pointer owns the handle.
            Binding {
                target: volumeSlider
                property: "value"
                value: sound.backend.volume
                when: !volumeSlider.pressed
                restoreMode: Binding.RestoreNone
            }
            Accessible.name: qsTr("Volume")
            onMoved: sound.backend.setVolume(Math.round(value))
            onPressedChanged: if (pressed) sound.backend.holdVolume(); else sound.backend.releaseVolume()
        }
        Text {
            width: 64
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: Math.round(volumeSlider.value)
            color: parent.enabled ? ShellTokens.text : ShellTokens.textSecondary
            font.pixelSize: 24
        }
    }
}
