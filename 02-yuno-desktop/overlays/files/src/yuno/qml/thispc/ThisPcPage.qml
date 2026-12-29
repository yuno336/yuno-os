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

    color: Kit.colors.bgBase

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
                // Keep section delegates and their fold state across device changes.
                model: ["folders", "drives", "phones", "network", "computers"]
                ColumnLayout {
                    id: group
                    required property string modelData
                    readonly property int items: page.model && page.model.sections.includes(modelData)
                        ? page.model.sectionCount(modelData) : 0
                    visible: !!page.model && (modelData === "drives" || items > 0)
                    Layout.fillWidth: true
                    Layout.bottomMargin: 4
                    spacing: 0
                    HomeSectionHeader {
                        id: heading
                        text: page.model ? page.model.sectionTitle(group.modelData) + " (" + group.items + ")" : ""
                        onFoldToggled: expanded = !expanded
                    }
                    Flow {
                        visible: heading.expanded
                        Layout.leftMargin: 8
                        Layout.fillWidth: true
                        spacing: page.tileSpacing
                        Repeater {
                            model: group.items > 0 ? page.model : null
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
