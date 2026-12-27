/*
 * SPDX-FileCopyrightText: 2026 yuno-os
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
import org.yuno.files.kit

Item {
    id: columns

    property string name: ""
    property string location: ""
    // room left at the start of the Name column (the row's icon)
    property int nameIndent: 0
    // room kept at the end for the hover buttons
    property int trailing: 72

    readonly property real nameWidth: (width - trailing) * 0.5

    Text {
        textFormat: Text.PlainText
        x: 12 + columns.nameIndent
        width: columns.nameWidth - 12 - columns.nameIndent
        anchors.verticalCenter: parent.verticalCenter
        text: columns.name
        font: Kit.caption
        color: Kit.colors.textPrimary
        elide: Text.ElideMiddle
    }
    Text {
        textFormat: Text.PlainText
        x: columns.nameWidth + 8
        width: columns.width - x - columns.trailing
        anchors.verticalCenter: parent.verticalCenter
        text: columns.location
        font: Kit.caption
        color: Kit.colors.textSecondary
        elide: Text.ElideMiddle
    }
}
