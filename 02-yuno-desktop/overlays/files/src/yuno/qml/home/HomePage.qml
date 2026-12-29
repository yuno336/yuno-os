/*
 * SPDX-FileCopyrightText: 2026 yuno-os
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
import QtQuick.Layouts
import org.yuno.files
import org.yuno.files.kit

Rectangle {
    id: page
    property var model: null
    color: Kit.colors.bgBase

    function focusFirst() {
        if (folders.expanded && quickRepeater.count > 0)
            quickRepeater.itemAt(0).forceActiveFocus()
        else
            folders.forceActiveFocus()
    }

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        contentHeight: column.implicitHeight + 12
        WheelScroll { target: flick }
        ColumnLayout {
            id: column
            x: 10
            y: 4
            width: Math.max(1, page.width - 20)
            spacing: 0
            HomeSectionHeader {
                id: folders
                text: i18nc("@title", "Frequent folders (%1)", quickRepeater.count)
                onFoldToggled: expanded = !expanded
            }
            Flow {
                id: grid
                Layout.fillWidth: true
                Layout.leftMargin: 18
                Layout.bottomMargin: 10
                visible: folders.expanded
                spacing: 6
                Repeater {
                    id: quickRepeater
                    model: page.model ? page.model.quickAccess : null
                    delegate: HomeCard {
                        pageModel: page.model
                        width: Math.min(222, grid.width)
                        onActivated: page.model.open(url)
                        onPinToggled: page.model.togglePin(url)
                    }
                }
            }
            HomeSectionHeader {
                id: recent
                visible: page.model && page.model.showRecent
                text: i18nc("@title", "Recent files (%1)", files.count)
                onFoldToggled: expanded = !expanded
            }
            Column {
                Layout.fillWidth: true
                Layout.leftMargin: 18
                visible: recent.visible && recent.expanded
                Repeater {
                    id: files
                    model: page.model ? page.model.recent : null
                    delegate: HomeFileRow {
                        pageModel: page.model
                        width: column.width - 18
                        onActivated: page.model.open(url)
                        onLocationRequested: page.model.openLocation(url)
                        onFavoriteToggled: page.model.toggleFavorite(url)
                    }
                }
                CommandButton {
                    visible: page.model && page.model.canShowMoreRecent
                    text: i18nc("@action:button", "Show more")
                    onClicked: page.model.showMoreRecent()
                }
            }
        }
    }
}
