/*
 * SPDX-FileCopyrightText: 2026 yuno-os
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.yuno.files
import org.yuno.files.kit

T.AbstractButton {
    id: header

    property bool expanded: true
    property bool expandable: true
    signal foldToggled()

    Layout.fillWidth: true
    Layout.bottomMargin: 2
    implicitWidth: row.implicitWidth + 16
    implicitHeight: 30
    hoverEnabled: expandable
    focusPolicy: expandable ? Qt.StrongFocus : Qt.NoFocus
    Accessible.role: expandable ? Accessible.Button : Accessible.Heading
    Accessible.name: text
    onClicked: if (expandable) foldToggled()

    background: Rectangle {
        radius: Kit.radiusControl
        color: header.expandable && header.down ? Kit.colors.fillSubtlePressed : header.expandable && header.hovered ? Kit.colors.fillSubtleHover : "transparent"
        x: -8
        width: parent.width
        FocusRing { visible: header.visualFocus }
    }
    contentItem: Item {
        RowLayout {
            id: row
            anchors.fill: parent
            spacing: 8
            Kirigami.Icon {
                visible: header.expandable
                implicitWidth: 12
                implicitHeight: 12
                source: "go-down-symbolic"
                color: Kit.colors.textSecondary
                isMask: true
                rotation: header.expanded ? 0 : -90
                Behavior on rotation { NumberAnimation { duration: Kit.durationFast; easing.type: Easing.OutCubic } }
            }
            Text {
                textFormat: Text.PlainText
                text: header.text
                font.family: Kit.bodyStrong.family
                font.weight: Font.Normal
                font.pixelSize: 15
                color: Kit.colors.textPrimary
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Kit.colors.strokeDividerSolid }
        }
    }
}
