// SPDX-License-Identifier: GPL-3.0-or-later
//
// T.Popup has no size of its own: without the two implicit sizes below
// a popup that only sets a width is 0 px high, and its items float over
// the page with nothing behind them.
import QtQuick
import QtQuick.Templates as T

T.Popup {
    id: flyout

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)
    padding: 4
    margins: 8

    background: Rectangle {
        color: Theme.flyout
    }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.durationFast; easing.type: Theme.easingFast }
        NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: Theme.durationNormal; easing.type: Theme.easingEnter }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.durationFaster }
    }
}
