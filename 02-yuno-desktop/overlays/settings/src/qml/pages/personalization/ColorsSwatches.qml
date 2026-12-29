// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import org.yuno.settings

Grid {
    id: grid

    // colours as "#rrggbb" strings or colors
    property var colors: [
        "#FFB900", "#FF8C00", "#F7630C", "#CA5010", "#DA3B01", "#EF6950", "#D13438", "#FF4343",
        "#E74856", "#E81123", "#EA005E", "#C30052", "#E3008C", "#BF0077", "#C239B3", "#9A0089",
        "#0078D7", "#0063B1", "#8E8CD8", "#6B69D6", "#8764B8", "#744DA9", "#B146C2", "#881798",
        "#0099BC", "#2D7D9A", "#00B7C3", "#038387", "#00B294", "#018574", "#00CC6A", "#10893E",
        "#7A7574", "#5D5A58", "#68768A", "#515C6B", "#567C73", "#486860", "#498205", "#107C10",
        "#767676", "#4C4A48", "#69797E", "#4A5459", "#647C64", "#525E54", "#847545", "#7E735F"
    ]
    property color current
    property bool currentShown: true
    signal picked(color color)

    columns: 8
    spacing: 2

    function same(a, b) {
        return Math.abs(a.r - b.r) + Math.abs(a.g - b.g) + Math.abs(a.b - b.b) < 0.03
    }

    Repeater {
        model: grid.colors
        delegate: T.AbstractButton {
            id: swatch
            required property var modelData
            required property int index
            readonly property color swatchColor: modelData
            readonly property bool chosen: grid.currentShown && grid.same(swatchColor, grid.current)
            width: 44
            height: 44
            hoverEnabled: true
            focusPolicy: Qt.StrongFocus
            Accessible.role: Accessible.RadioButton
            Accessible.name: Qt.colorEqual(swatchColor, "#0078D7") ? i18n("Windows blue") : swatchColor.toString()
            Accessible.checked: chosen
            onClicked: grid.picked(swatchColor)
            Keys.onRightPressed: nextItemInFocusChain().forceActiveFocus(Qt.TabFocusReason)
            Keys.onLeftPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.BacktabFocusReason)
            contentItem: Item {
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: swatch.hovered ? 1 : 0
                    radius: 0
                    color: swatch.swatchColor
                    border.width: 1
                    border.color: Theme.night ? "#33ffffff" : "#33000000"
                    Behavior on anchors.margins { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easingFast } }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: 0
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.text
                    visible: swatch.chosen
                }
                Glyph {
                    anchors.centerIn: parent
                    visible: swatch.chosen
                    name: "check"
                    size: 14
                    weight: 2
                    color: Theme.contrast(swatch.swatchColor, "#000000") >= Theme.contrast(swatch.swatchColor, "#ffffff")
                         ? "#000000" : "#ffffff"
                }
                FocusRing { shown: swatch.visualFocus }
            }
        }
    }
}
