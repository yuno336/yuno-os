// SPDX-License-Identifier: GPL-3.0-or-later
// Shown where a page is named in the layout but its file is not built
// yet. It says so plainly instead of leaving an empty frame.
import QtQuick
import QtQuick.Layouts
import org.yuno.settings

Item {
    id: page

    property string pageName: ""
    property string summary: ""
    property string iconName: "preferences-system"

    Accessible.role: Accessible.StaticText
    Accessible.name: page.pageName
    Accessible.description: i18n("This page is on its way.")

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - 2 * Theme.contentPadding, 420)
        spacing: Theme.s2

        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 96
            implicitHeight: 96

            SettingsIcon {
                anchors.centerIn: parent
                width: 48
                height: 48
                source: page.iconName
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.topMargin: Theme.s3
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font: Theme.subtitle
            color: Theme.text
            text: page.pageName
            visible: text.length > 0
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font: Theme.body
            color: Theme.textSecondary
            text: page.summary
            visible: text.length > 0
        }

        Text {
            Layout.fillWidth: true
            Layout.topMargin: Theme.s2
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font: Theme.caption
            color: Theme.textTertiary
            text: i18n("This page is on its way. It will be here in the next update.")
        }
    }
}
