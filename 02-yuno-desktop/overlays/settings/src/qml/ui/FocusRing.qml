// SPDX-License-Identifier: GPL-3.0-or-later
// The keyboard focus ring: 2 px outer line and 1 px inner line outside
// the control. It shows for the keyboard
// only (a control's visualFocus), never after a click.
import QtQuick

Item {
    id: ring

    property bool shown: false
    // the corner radius of the control
    property real radius: Theme.radiusControl

    anchors.fill: parent
    anchors.margins: -Theme.focusRingOffset
    visible: shown
    Accessible.ignored: true

    Rectangle {
        anchors.fill: parent
        radius: 0
        color: "transparent"
        border.width: 2
        border.color: Theme.focusOuter
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: 0
        color: "transparent"
        border.width: 1
        border.color: Theme.focusInner
    }
}
