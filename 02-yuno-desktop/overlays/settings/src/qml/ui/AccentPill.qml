// SPDX-License-Identifier: GPL-3.0-or-later
// The small vertical accent bar that marks the chosen item of a list
// or of the navigation pane, with its gradient and glow. In the Windows
// 10 look it is a square bar of plain accent, without the glow.
import QtQuick

Item {
    id: pill

    implicitWidth: Theme.pillWidth
    implicitHeight: Theme.pillHeight
    Accessible.ignored: true

    Glow {
        radius: 0
        spread: 6
        visible: Theme.night && !Theme.windows10
    }
    Rectangle {
        objectName: "pillFill"
        anchors.fill: parent
        radius: 0
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.accent }
            GradientStop { position: 1; color: Theme.windows10 ? Theme.accent : Theme.accentGlowEnd }
        }
    }
}
