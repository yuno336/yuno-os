// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T

T.AbstractButton {
    id: control

    // a card that holds the switch shows its hover and press here
    // Rows with their own labels can leave this empty.
    property string stateText: ""
    property bool externalHover: false
    property bool externalPress: false
    // for the gallery: "hover", "pressed" or "focus" shown at rest
    property string previewState: ""

    readonly property bool showHover: enabled && (hovered || externalHover || previewState === "hover")
    readonly property bool showPressed: enabled && (down || externalPress || previewState === "pressed")

    checkable: true
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    implicitWidth: Theme.toggleWidth + (stateText ? 12 + stateLabel.contentWidth : 0)
    implicitHeight: Theme.toggleHeight
    padding: 0

    Accessible.role: Accessible.CheckBox
    Accessible.name: text
    Accessible.checkable: true
    Accessible.checked: checked

    indicator: null
    contentItem: Text {
        id: stateLabel
        leftPadding: control.mirrored ? 0 : Theme.toggleWidth + 12
        rightPadding: control.mirrored ? Theme.toggleWidth + 12 : 0
        verticalAlignment: Text.AlignVCenter
        text: control.stateText
        font: Theme.body
        color: control.enabled ? Theme.text : Theme.textDisabled
        Accessible.ignored: true
    }

    background: Item {
        implicitWidth: Theme.toggleWidth
        implicitHeight: Theme.toggleHeight

        Rectangle {
            id: track
            width: Theme.toggleWidth
            height: Theme.toggleHeight
            anchors.verticalCenter: parent.verticalCenter
            x: control.mirrored ? parent.width - width : 0
            radius: height / 2
            border.width: control.checked ? 0 : 2
            border.color: !control.enabled ? Theme.textDisabled : control.showHover ? Theme.text : Theme.strokeControl
            color: !control.checked ? "transparent" : !control.enabled ? Theme.accentDisabled
                 : control.showPressed ? Theme.accentPressed : Theme.accent
        }
        Rectangle {
            id: knob
            readonly property real size: control.showHover && !control.showPressed ? Theme.toggleKnobHover : Theme.toggleKnob
            width: size
            height: size
            radius: height / 2
            anchors.verticalCenter: parent.verticalCenter
            // 4 px from the end at rest, 3 px when it grows
            x: {
                const margin = (Theme.toggleHeight - height) / 2
                const onRight = control.checked !== control.mirrored
                return track.x + (onRight ? track.width - width - margin : margin)
            }
            color: control.checked ? (control.enabled ? Theme.textOnAccent : Theme.textDisabled)
                                   : (control.enabled ? track.border.color : Theme.textDisabled)
            Behavior on x { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easingFast } }
            Behavior on width { NumberAnimation { duration: Theme.durationFaster } }
            Behavior on height { NumberAnimation { duration: Theme.durationFaster } }
        }

        FocusRing {
            shown: control.visualFocus || control.previewState === "focus"
            radius: Theme.toggleHeight / 2
        }
    }
}
