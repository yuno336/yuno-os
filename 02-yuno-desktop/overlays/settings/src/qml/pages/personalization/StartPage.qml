// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.yuno.settings

PageScaffold {
    title: i18nc("@title settings page", "Start")

    StartSettings { id: start }

    component StartOption: Column {
        id: option
        property string searchId
        property alias label: caption.text
        property alias checked: control.checked
        signal changedByUser(bool value)

        Layout.fillWidth: true
        Layout.maximumWidth: 450
        Layout.bottomMargin: 16
        spacing: 10

        Text {
            id: caption
            width: parent.width
            wrapMode: Text.WordWrap
            font: Theme.body
            lineHeightMode: Text.FixedHeight
            lineHeight: 18
            color: option.enabled ? Theme.text : Theme.textDisabled
        }
        ToggleSwitch {
            id: control
            text: option.label
            stateText: checked ? i18n("On") : i18n("Off")
            onToggled: option.changedByUser(checked)
        }
    }

    StartOption {
        Layout.topMargin: 12
        label: i18n("Show recently added apps")
        enabled: start.recentAppsFollowed
        checked: start.recentApps
        onChangedByUser: value => start.recentApps = value
    }
    StartOption {
        label: i18n("Show most used apps")
        enabled: start.mostUsedFollowed
        checked: start.mostUsed
        onChangedByUser: value => start.mostUsed = value
    }
    HyperlinkButton {
        property string searchId: "start-folders"
        visible: Router.isAvailable("personalization/start-folders")
        text: i18n("Choose which folders appear on Start")
        font: Theme.body
        onClicked: Router.navigate("personalization/start-folders")
    }
}
