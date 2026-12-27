/*
 * SPDX-FileCopyrightText: 2026 yuno-os
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
import QtQuick.Layouts
import org.yuno.files
import org.yuno.files.kit

// This PC (explorer spec 1.10, 3.10): "Devices and drives" with a usage
// bar per drive, then "Phones and cameras" and "Network locations" when
// there are any.
Rectangle {
    id: page

    property var model: null
    property url selectedUrl: ""
    readonly property int sideMargin: 10
    readonly property int tileWidth: 248
    readonly property int tileSpacing: 6

    color: "#191919"

    function focusFirst() {
        column.forceActiveFocus()
    }

    Flickable {
        id: flick
        WheelScroll { target: flick }
        anchors.fill: parent
        contentHeight: column.implicitHeight + 2 * page.sideMargin
        clip: true

        ColumnLayout {
            id: column
            x: page.sideMargin
            y: page.sideMargin - 8
            width: page.width - 2 * page.sideMargin
            spacing: 0

            Repeater {
                model: page.model ? page.model.sections : []
                ColumnLayout {
                    id: group
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.bottomMargin: 4
                    spacing: 0
                    HomeSectionHeader {
                        id: heading
                        text: page.model.sectionTitle(group.modelData) + " (" + page.model.sectionCount(group.modelData) + ")"
                        onFoldToggled: expanded = !expanded
                    }
                    Flow {
                        visible: heading.expanded
                        Layout.leftMargin: 8
                        Layout.fillWidth: true
                        spacing: page.tileSpacing
                        Repeater {
                            model: page.model
                            DriveTile {
                                pageModel: page.model
                                selected: page.selectedUrl == url
                                onClicked: page.selectedUrl = url
                                visible: section === group.modelData
                                width: Math.min(page.tileWidth, Math.max(1, page.width - 2 * page.sideMargin - 8))
                                onActivated: connected ? page.model.open(url) : page.model.reconnect(url)
                                onPropertiesRequested: page.model.properties(url)
                            }
                        }
                    }
                }
            }

            Text {
                visible: page.model && page.model.count === 0
                textFormat: Text.PlainText
                text: i18nc("@info This PC with no drive", "No drives found.")
                font: Kit.body
                color: Kit.colors.textSecondary
            }
        }
    }
}
