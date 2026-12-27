// SPDX-License-Identifier: GPL-3.0-or-later
// A slider: a 4 px rail, the accent part up to the thumb, and a 20 px
// thumb with an accent centre that grows on hover and shrinks while
// held. The value shows above the thumb while it is dragged.
import QtQuick
import QtQuick.Templates as T

T.Slider {
    id: control

    // how the value reads in the bubble ("40 %", "1.5x")
    property var textFromValue: (value) => Math.round(value).toString()
    // for the gallery: "hover", "pressed" or "focus" shown at rest
    property string previewState: ""

    readonly property bool showHover: enabled && (hovered || previewState === "hover")
    readonly property bool showPressed: enabled && (pressed || previewState === "pressed")

    implicitWidth: horizontal ? Theme.sliderWidth : Theme.sliderThumb
    implicitHeight: horizontal ? Theme.controlHeight : Theme.sliderWidth
    padding: Theme.sliderThumb / 2
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus

    Accessible.role: Accessible.Slider
    Accessible.description: textFromValue(value)

    background: Item {
        x: control.leftPadding + (control.horizontal ? 0 : (control.availableWidth - Theme.sliderTrack) / 2)
        y: control.topPadding + (control.horizontal ? (control.availableHeight - Theme.sliderTrack) / 2 : 0)
        width: control.horizontal ? control.availableWidth : Theme.sliderTrack
        height: control.horizontal ? Theme.sliderTrack : control.availableHeight

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusSmall
            color: control.enabled ? Qt.alpha(Theme.strokeStrong, 0.6) : Theme.controlDisabled
        }
        // the filled part, from the start of the rail to the thumb
        Rectangle {
            readonly property real reach: control.visualPosition
            x: control.horizontal && control.mirrored ? parent.width * reach : 0
            y: control.horizontal ? 0 : parent.height * reach
            width: control.horizontal ? parent.width * (control.mirrored ? 1 - reach : reach) : parent.width
            height: control.horizontal ? parent.height : parent.height * (1 - reach)
            radius: Theme.radiusSmall
            color: control.enabled ? Theme.accent : Theme.accentDisabled
        }
    }

    handle: Item {
        x: control.leftPadding + (control.horizontal ? control.visualPosition * control.availableWidth : control.availableWidth / 2) - width / 2
        y: control.topPadding + (control.horizontal ? control.availableHeight / 2 : control.visualPosition * control.availableHeight) - height / 2
        width: Theme.sliderThumb
        height: Theme.sliderThumb

        Rectangle {
            anchors.centerIn: parent
            width: control.horizontal ? 8 : Theme.sliderThumb
            height: control.horizontal ? Theme.sliderThumb : 8
            color: !control.enabled ? Theme.textDisabled : control.showPressed ? Theme.textSecondary
                 : control.showHover ? Theme.text : Theme.accent
        }
        FocusRing {
            shown: control.visualFocus || control.previewState === "focus"
            radius: 0
        }

        // the value, above the thumb while it moves
        Rectangle {
            visible: control.pressed
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: 8
            width: bubbleText.implicitWidth + 16
            height: 28
            radius: 0
            color: Theme.flyout
            Text {
                id: bubbleText
                anchors.centerIn: parent
                text: control.textFromValue(control.value)
                font: Theme.caption
                color: Theme.text
            }
        }
    }
}
