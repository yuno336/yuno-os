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
            color: Theme.text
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
        searchId: "start-layout"
        label: i18n("Show more tiles on Start")
        checked: start.layout === "pins"
        onChangedByUser: value => start.layout = value ? "pins" : "default"
    }
    // Leave unsupported options read-only until the shell exposes them.
    StartOption {
        label: i18n("Show app list in Start menu")
        enabled: false
        checked: true
    }
    StartOption {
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
    StartOption {
        label: i18n("Use Start full screen")
        enabled: false
        checked: false
    }
    StartOption {
        label: i18n("Show recently opened items in Jump Lists on Start or the taskbar and in File Explorer Quick Access")
        enabled: false
        checked: true
    }
    HyperlinkButton {
        property string searchId: "start-folders"
        visible: Router.isAvailable("personalization/start-folders")
        text: i18n("Choose which folders appear on Start")
        font: Theme.body
        onClicked: Router.navigate("personalization/start-folders")
    }
}
