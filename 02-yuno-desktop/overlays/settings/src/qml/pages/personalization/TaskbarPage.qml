// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.yuno.settings

PageScaffold {
    id: page

    crumbs: [{ text: i18nc("@title settings category", "Personalization"), target: "personalization" },
             { text: i18nc("@title settings page", "Taskbar") }]

    TaskbarSettings { id: taskbar }

    InfoBar {
        objectName: "unreachableBar"
        Layout.fillWidth: true
        visible: taskbar.ready && !taskbar.available && !taskbar.hyprland
        severity: "warning"
        title: i18n("Taskbar")
        message: i18n("Yuno can't reach the taskbar right now. Your changes will apply once it's back.")
        closable: false
    }

    component Option: ToggleCard {
        Layout.maximumWidth: 448
        id: option
        property bool value: false
        Binding on checked { value: option.value }
    }

    component Choice: ComboCard {
        Layout.maximumWidth: 448
        Layout.bottomMargin: 10
    }

    // These modes have no corresponding shell setting. The desktop
    // corner supports clicking only, so hover Peek stays unavailable.
    Option {
        title: i18n("Lock the taskbar")
        value: true
        enabled: false
    }
    Option {
        searchId: "auto-hide"
        title: i18n("Automatically hide the taskbar in desktop mode")
        enabled: taskbar.layoutAvailable
        value: taskbar.autoHide
        onToggled: taskbar.autoHide = checked
    }
    Option {
        title: i18n("Automatically hide the taskbar in tablet mode")
        enabled: false
    }
    Option {
        searchId: "small-buttons"
        title: i18n("Use small taskbar buttons")
        enabled: taskbar.available && taskbar.yunoTasks
        value: taskbar.smallButtons === "always"
        onToggled: taskbar.smallButtons = checked ? "always" : "never"
    }
    Option {
        title: i18n("Use Peek to preview the desktop when you move your mouse to the Show desktop button at the end of the taskbar")
        enabled: false
    }
    Option {
        searchId: "badges"
        title: i18n("Show badges on taskbar buttons")
        enabled: taskbar.available && taskbar.yunoTasks
        value: taskbar.badges
        onToggled: taskbar.badges = checked
    }

    Choice {
        id: positionChoice
        searchId: "taskbar-position"
        title: i18n("Taskbar location on screen")
        enabled: taskbar.layoutAvailable
        comboBox.objectName: "positionChoice"
        comboBox.width: Math.min(positionChoice.width, 340)
        readonly property var edges: ["bottom", "top", "left", "right"]
        model: [i18n("Bottom"), i18n("Top"), i18n("Left"), i18n("Right")]
        currentIndex: Math.max(0, edges.indexOf(taskbar.position))
        onActivated: index => taskbar.position = edges[index]
    }
    Choice {
        id: combineChoice
        searchId: "combine"
        title: i18n("Combine taskbar buttons")
        enabled: taskbar.available && !taskbar.hyprland
        comboBox.width: combineChoice.width
        readonly property var modes: ["always", "full", "never"]
        model: [i18n("Always, hide labels"), i18n("When taskbar is full"), i18n("Never")]
        currentIndex: Math.max(0, modes.indexOf(taskbar.combine))
        onActivated: index => taskbar.combine = modes[index]
    }

    SectionHeader { text: i18n("Notification area") }

    property string iconList: ""
    component IconLink: HyperlinkButton {
        required property string searchId
        Layout.topMargin: 12
        Layout.maximumWidth: Math.max(0, page.width - 2 * Theme.contentPadding)
        enabled: !taskbar.hyprland
        onClicked: page.iconList = page.iconList === searchId ? "" : searchId
    }
    IconLink {
        searchId: "other-tray-icons"
        text: i18n("Select which icons appear on the taskbar")
    }
    InfoCard {
        copyable: false
        visible: page.iconList === "other-tray-icons" && !taskbar.otherIcons.length
        title: i18n("Apps that put an icon in the system tray show up here.")
    }
    Repeater {
        model: page.iconList === "other-tray-icons" ? taskbar.otherIcons : []
        delegate: Option {
            required property var modelData
            title: modelData.name
            enabled: taskbar.available
            value: modelData.on
            onToggled: taskbar.setOtherIcon(modelData.id, checked)
        }
    }
    IconLink {
        searchId: "system-tray-icons"
        text: i18n("Turn system icons on or off")
    }
    Repeater {
        model: page.iconList === "system-tray-icons" ? taskbar.systemIcons : []
        delegate: Option {
            required property var modelData
            title: modelData.name
            enabled: taskbar.available
            value: modelData.on
            onToggled: taskbar.setSystemIcon(modelData.id, checked)
        }
    }

    SectionHeader { text: i18n("Multiple displays") }
    Option {
        searchId: "all-displays"
        title: i18n("Show taskbar on all displays")
        enabled: taskbar.severalDisplays
        value: taskbar.allDisplays
        onToggled: taskbar.allDisplays = checked
    }
    Choice {
        searchId: "multi-display-apps"
        title: i18n("Show taskbar buttons on")
        enabled: taskbar.severalDisplays && taskbar.allDisplays
        readonly property var modes: ["all", "main-and-window", "window-only"]
        model: [i18n("All taskbars"), i18n("Main taskbar and taskbar where window is open"),
                i18n("Taskbar where window is open")]
        currentIndex: Math.max(0, modes.indexOf(taskbar.multiDisplayButtons))
        onActivated: index => taskbar.multiDisplayButtons = modes[index]
    }

    SectionHeader { text: i18n("Additional settings") }
    Option {
        searchId: "show-desktop-corner"
        title: i18n("Show the desktop button at the end of the taskbar")
        enabled: taskbar.available
        value: taskbar.showDesktopCorner
        onToggled: taskbar.showDesktopCorner = checked
    }
    Option {
        searchId: "task-view"
        title: i18n("Show Task View button")
        enabled: taskbar.available
        value: taskbar.taskView
        onToggled: taskbar.taskView = checked
    }
    Option {
        searchId: "flashing"
        title: i18n("Allow taskbar buttons to flash")
        enabled: taskbar.available && taskbar.yunoTasks
        value: taskbar.flashing
        onToggled: taskbar.flashing = checked
    }
    Option {
        searchId: "recent-searches"
        title: i18n("Show recent searches when I open search")
        enabled: taskbar.available && taskbar.yunoStart
        value: taskbar.recentSearches
        onToggled: taskbar.recentSearches = checked
    }
    Choice {
        searchId: "search"
        title: i18n("Search")
        enabled: taskbar.available
        readonly property var modes: ["hidden", "icon", "iconlabel", "box"]
        model: [i18n("Hide"), i18n("Search icon only"), i18n("Search icon and label"),
                i18n("Search box")].slice(0, taskbar.yunoStart ? 4 : 2)
        currentIndex: Math.max(0, model.length > modes.indexOf(taskbar.search) ? modes.indexOf(taskbar.search) : 0)
        onActivated: index => taskbar.search = modes[index]
    }
    Card {
        stacked: true
        Layout.maximumWidth: 448
        searchId: "icon-size"
        title: i18n("Taskbar icon size")
        enabled: taskbar.yunoTasks || taskbar.hyprland
        Slider {
            objectName: "iconSizeSlider"
            width: Theme.sliderWidth
            from: 16
            to: 40
            stepSize: 2
            snapMode: Slider.SnapAlways
            value: taskbar.iconSize
            Accessible.name: i18n("Taskbar icon size")
            onMoved: taskbar.iconSize = Math.round(value)
        }
    }
    Card {
        stacked: true
        Layout.maximumWidth: 448
        searchId: "bar-height"
        title: i18n("Taskbar height")
        enabled: taskbar.yunoTasks || taskbar.hyprland
        Slider {
            objectName: "barHeightSlider"
            width: Theme.sliderWidth
            from: 40
            to: 72
            stepSize: 2
            snapMode: Slider.SnapAlways
            value: taskbar.barHeight
            Accessible.name: i18n("Taskbar height")
            onMoved: taskbar.barHeight = Math.round(value)
        }
    }
}
