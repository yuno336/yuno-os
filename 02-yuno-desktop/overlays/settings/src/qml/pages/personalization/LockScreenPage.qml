// SPDX-License-Identifier: GPL-3.0-or-later
// Personalization > Lock screen: Windows 10 bottom-left clock/date preview,
// picture picker, sign-in mirror toggle, and lock content options.
import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import org.yuno.settings

PageScaffold {
    id: page

    crumbs: [{ text: i18nc("@title settings category", "Personalization"), target: "personalization" },
             { text: i18nc("@title settings page", "Lock screen") }]

    LockScreenSettings { id: lock }
    BackgroundSettings { id: background }

    readonly property bool yunoPicture: lock.image.toString() === ""
    readonly property url yunoWallpaper: background.wallpapers.length > 0 ? background.wallpapers[0].preview : ""

    readonly property var tiles: {
        const list = []
        const seen = {}
        for (const url of lock.recentImages) {
            const key = url.toString()
            if (!seen[key]) {
                seen[key] = true
                list.push({ url: key, preview: url, name: "" })
            }
        }
        for (const w of background.wallpapers) {
            const key = w.preview.toString()
            if (!seen[key] && list.length < 9) {
                seen[key] = true
                list.push({ url: key, preview: w.preview, name: w.name })
            }
        }
        return list
    }

    // Windows 10 lock screen preview: sharp 0 px frame, bottom-left light clock + long date.
    Rectangle {
        Layout.alignment: Qt.AlignLeft
        Layout.bottomMargin: Theme.s3
        implicitWidth: 320
        implicitHeight: 180
        radius: 0
        color: Theme.backdropSolid
        border.width: 1
        border.color: Theme.strokeStrong
        clip: true
        Accessible.role: Accessible.Graphic
        Accessible.name: i18nc("@info", "Lock screen preview")

        Image {
            anchors.fill: parent
            source: page.yunoPicture ? page.yunoWallpaper : lock.image
            sourceSize: Qt.size(640, 360)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Math.round(parent.height * 0.55)
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: "#99000000" }
            }
        }
        Column {
            anchors { left: parent.left; leftMargin: 16; bottom: parent.bottom; bottomMargin: 18 }
            spacing: 2
            Text {
                visible: lock.showClock
                text: Qt.formatTime(new Date(), Qt.locale().timeFormat(Locale.ShortFormat))
                font.family: Theme.body.family
                font.pixelSize: 34
                font.weight: Font.Light
                color: "#FFFFFF"
            }
            Text {
                visible: lock.showDate
                text: new Date().toLocaleDateString(Qt.locale(), Locale.LongFormat)
                font.family: Theme.body.family
                font.pixelSize: 12
                font.weight: Font.Normal
                color: "#FFFFFF"
            }
        }
    }

    Card {
        Layout.fillWidth: true
        searchId: "lock-picture"
        iconName: "org.yuno.settings-lock-screen"
        iconFallback: "system-lock-screen"
        title: i18nc("@title", "Personalize your lock screen")
        description: page.yunoPicture ? i18nc("@info", "The Yuno picture") : i18nc("@info", "Your picture")
        Button {
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            visible: !page.yunoPicture
            text: i18nc("@action:button", "Use the Yuno picture")
            onClicked: lock.useYunoPicture()
        }
        Button {
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            text: i18nc("@action:button", "Browse photos")
            onClicked: photoDialog.open()
        }
    }

    Flow {
        Layout.fillWidth: true
        Layout.topMargin: Theme.s1
        spacing: Theme.s2
        visible: page.tiles.length > 0
        Repeater {
            model: page.tiles
            delegate: BackgroundTile {
                required property var modelData
                source: modelData.preview
                label: modelData.name
                selected: lock.image.toString() === modelData.url
                onClicked: lock.setPicture(modelData.url)
            }
        }
    }

    ToggleCard {
        id: onSignIn
        Layout.fillWidth: true
        Layout.topMargin: Theme.s3
        searchId: "sign-in-picture"
        iconName: "org.yuno.settings-lock-screen"
        iconFallback: "system-lock-screen"
        title: i18nc("@title", "Show the lock screen picture on the sign-in screen")
        description: page.yunoPicture ? i18nc("@info", "The sign-in screen shows the Yuno picture already")
                                      : i18nc("@info", "Anyone who can see this PC can see the picture. Needs root access.")
        enabled: !page.yunoPicture && !lock.busy
        checked: lock.onSignIn || page.yunoPicture
        onCheckedChanged: if (enabled && checked !== lock.onSignIn) lock.setOnSignIn(checked)
    }

    SectionHeader { text: i18nc("@title:group", "Lock screen content") }
    ToggleCard {
        id: clockToggle
        Layout.fillWidth: true
        searchId: "lock-clock"
        iconName: "org.yuno.settings-lock-screen"
        iconFallback: "clock"
        title: i18nc("@title", "Show the clock")
        checked: lock.showClock
        onToggled: {
            lock.showClock = checked
            clockToggle.checked = Qt.binding(() => lock.showClock)
        }
    }
    ToggleCard {
        id: dateToggle
        Layout.fillWidth: true
        searchId: "lock-date"
        iconName: "org.yuno.settings-lock-screen"
        iconFallback: "view-calendar"
        title: i18nc("@title", "Show the date")
        checked: lock.showDate
        onToggled: {
            lock.showDate = checked
            dateToggle.checked = Qt.binding(() => lock.showDate)
        }
    }
    ToggleCard {
        id: mediaToggle
        Layout.fillWidth: true
        searchId: "lock-media"
        iconName: "org.yuno.settings-lock-screen"
        iconFallback: "multimedia-player"
        title: i18nc("@title", "Show the media card")
        checked: lock.showMediaControls
        onToggled: {
            lock.showMediaControls = checked
            mediaToggle.checked = Qt.binding(() => lock.showMediaControls)
        }
    }

    SectionHeader { text: i18nc("@title:group", "Related settings") }
    NavCard {
        Layout.fillWidth: true
        searchId: "screen-timeout"
        iconName: "org.yuno.settings-power"
        iconFallback: "battery"
        title: i18nc("@title", "Screen timeout")
        description: i18nc("@info", "The screen locks when it turns off")
        target: "system/power"
    }
    NavCard {
        Layout.fillWidth: true
        iconName: "org.yuno.settings-background"
        iconFallback: "preferences-desktop-wallpaper"
        title: i18nc("@title settings page", "Background")
        target: "personalization/background"
    }

    FileDialog {
        id: photoDialog
        title: i18nc("@title:window", "Choose a photo")
        fileMode: FileDialog.OpenFile
        currentFolder: background.picturesFolder()
        nameFilters: [i18nc("@item file type", "Pictures (*.jpg *.jpeg *.png *.webp)")]
        onAccepted: lock.setPicture(selectedFile)
    }

    ContentDialog {
        id: signInError
        title: i18nc("@title:window", "Couldn't change the sign-in screen")
        closeText: i18nc("@action:button", "Close")
    }

    Connections {
        target: lock
        function onSignInFailed(reason) {
            onSignIn.checked = Qt.binding(() => lock.onSignIn || page.yunoPicture)
            if (reason === "cancelled")
                return
            signInError.text = reason === "picture"
                ? i18n("The sign-in screen can show PNG, JPEG and WebP pictures up to 32 MB. Your lock screen still has this picture.")
                : i18n("Something went wrong. Your lock screen still has this picture.")
            signInError.open()
        }
    }
}
