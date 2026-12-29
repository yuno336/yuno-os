// Yuno on-screen display for levels, status messages and media controls.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris
import org.yuno.ui
import org.yuno.shell

Item {
    id: root

    // --- set by plasmashell, through Osd.qml ------------------------------
    // how long the window stays: in, 1.5 s, out
    property int timeout: 167 + 1500 + 167
    // a number when showingProgress, else the words to show
    property var osdValue
    property int osdMaxValue: 100
    // with a number: what it is about (a display, a player)
    property string osdAdditionalText: ""
    property string icon
    property bool showingProgress: false

    // --- set by Osd.qml ---------------------------------------------------
    // the window is on screen
    property bool shownWindow: false

    // --- read by Osd.qml --------------------------------------------------
    // something on it takes clicks
    readonly property bool interactive: mediaShown && shownWindow

    // --- sizes --------------------------------------------------------------
    readonly property int pillHeight: showingProgress ? 148 : 48
    readonly property int pillMinWidth: 192
    readonly property int pillMaxWidth: 400
    readonly property int pillPadding: 16
    readonly property int gap: 12
    readonly property int glyphSize: 20
    readonly property int trackWidth: 8
    readonly property int trackHeight: 76
    readonly property int cardWidth: 360
    readonly property int cardHeight: 76
    readonly property int cardGap: 8
    readonly property int coverSize: 48
    readonly property int mediaButtonSize: 32
    readonly property int shadowRoom: 0
    readonly property int slideDistance: 8

    // --- state --------------------------------------------------------------
    readonly property real number: Number(osdValue) || 0
    readonly property real fraction: Math.min(1, Math.max(0, root.number / Math.max(1, root.osdMaxValue)))
    readonly property bool volume: showingProgress && icon.startsWith("audio-volume")
    readonly property var player: mpris.currentPlayer
    readonly property bool hasMedia: player !== null && player !== undefined
        && (player.track ?? "") !== ""
        && (player.playbackStatus === Mpris.PlaybackStatus.Playing
            || player.playbackStatus === Mpris.PlaybackStatus.Paused)
    readonly property bool mediaShown: volume && hasMedia
    readonly property bool playing: hasMedia && player.playbackStatus === Mpris.PlaybackStatus.Playing

    width: Math.max(pill.width, mediaShown ? cardWidth : 0) + 2 * shadowRoom
    height: pillHeight + (mediaShown ? cardHeight + cardGap : 0) + 2 * shadowRoom
    implicitWidth: width
    implicitHeight: height

    // plasmashell showed the window, or showed it again with new values
    function show() {
        exitAnimation.stop();
        if (content.opacity < 1 && !enterAnimation.running) {
            enterAnimation.restart();
        }
        exitTimer.interval = Math.max(0, timeout - ShellTokens.durationFast);
        exitTimer.restart();
    }

    // the window is gone: start from nothing next time
    function hidden() {
        enterAnimation.stop();
        exitAnimation.stop();
        exitTimer.stop();
        content.opacity = 0;
        content.slide = slideDistance;
    }

    onOsdValueChanged: if (shownWindow) show()
    onIconChanged: if (shownWindow) show()
    onOsdAdditionalTextChanged: if (shownWindow) show()

    Mpris.Mpris2Model {
        id: mpris
    }

    Timer {
        id: exitTimer
        onTriggered: exitAnimation.restart()
    }

    ParallelAnimation {
        id: enterAnimation
        NumberAnimation {
            target: content; property: "opacity"; to: 1
            duration: ShellTokens.durationFast; easing: Motion.entrance
        }
        NumberAnimation {
            target: content; property: "slide"; to: 0
            duration: ShellTokens.durationFast; easing: Motion.entrance
        }
    }

    ParallelAnimation {
        id: exitAnimation
        NumberAnimation {
            target: content; property: "opacity"; to: 0
            duration: ShellTokens.durationFast; easing: Motion.exit
        }
        NumberAnimation {
            target: content; property: "slide"; to: root.slideDistance
            duration: ShellTokens.durationFast; easing: Motion.exit
        }
    }

    Item {
        id: content
        objectName: "osdContent"
        property real slide: root.slideDistance
        anchors.fill: parent
        opacity: 0
        transform: Translate { y: content.slide }

        // --- media card -----------------------------------------------------
        Rectangle {
            id: card
            objectName: "osdMediaCard"
            width: root.cardWidth
            height: root.cardHeight
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: pill.top
            anchors.bottomMargin: root.cardGap
            visible: root.mediaShown

            radius: 0
            color: "#E6101010"
            border.width: 1
            border.color: "#26FFFFFF"

            RowLayout {
                anchors.fill: parent
                anchors.margins: (root.cardHeight - root.coverSize) / 2
                spacing: root.gap

                Item {
                    Layout.preferredWidth: root.coverSize
                    Layout.preferredHeight: root.coverSize

                    Rectangle {
                        anchors.fill: parent
                        radius: 0
                        color: "#262626"
                        visible: cover.status !== Image.Ready
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 24
                            height: 24
                            source: "view-media-track"
                            isMask: true
                            color: "#D0D0D0"
                        }
                    }
                    Image {
                        id: cover
                        objectName: "osdCover"
                        anchors.fill: parent
                        source: root.player ? root.player.artUrl : ""
                        sourceSize.width: root.coverSize * 2
                        sourceSize.height: root.coverSize * 2
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 0

                    Text {
                        objectName: "osdMediaTitle"
                        Layout.fillWidth: true
                        text: root.player ? (root.player.track ?? "") : ""
                        font: Tokens.bodyStrong
                        color: "#FFFFFF"
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        objectName: "osdMediaArtist"
                        Layout.fillWidth: true
                        text: root.player ? (root.player.artist || root.player.identity || "") : ""
                        font: Tokens.caption
                        color: "#D0D0D0"
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        visible: text !== ""
                    }
                }

                RowLayout {
                    spacing: 2
                    MediaButton {
                        objectName: "osdPrevious"
                        iconName: "media-skip-backward"
                        label: i18nd("yuno_shell_osd", "Previous track")
                        enabled: root.player ? root.player.canGoPrevious : false
                        onClicked: root.player.Previous()
                    }
                    MediaButton {
                        objectName: "osdPlayPause"
                        iconName: root.playing ? "media-playback-pause" : "media-playback-start"
                        label: root.playing ? i18nd("yuno_shell_osd", "Pause") : i18nd("yuno_shell_osd", "Play")
                        enabled: root.player ? (root.playing ? root.player.canPause : root.player.canPlay) : false
                        onClicked: root.player.PlayPause()
                    }
                    MediaButton {
                        objectName: "osdNext"
                        iconName: "media-skip-forward"
                        label: i18nd("yuno_shell_osd", "Next track")
                        enabled: root.player ? root.player.canGoNext : false
                        onClicked: root.player.Next()
                    }
                }
            }
        }

        // Keep the upstream object name for both display modes.
        Rectangle {
            id: pill
            objectName: "osdPill"
            readonly property real naturalWidth: 2 * root.pillPadding
                + (glyph.visible ? root.glyphSize + root.gap : 0)
                + Math.ceil(label.implicitWidth)
            width: root.showingProgress ? 56
                : Math.min(root.pillMaxWidth, Math.max(root.pillMinWidth, naturalWidth))
            height: root.pillHeight
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.shadowRoom
            radius: 0
            color: "#E6101010"
            border.width: 1
            border.color: "#26FFFFFF"

            Accessible.role: Accessible.StatusBar
            Accessible.name: root.showingProgress
                ? [additional.text, valueText.text].filter(s => s !== "").join(" ")
                : label.text

            Kirigami.Icon {
                id: glyph
                objectName: "osdGlyph"
                width: root.glyphSize
                height: root.glyphSize
                x: root.showingProgress ? (parent.width - width) / 2 : root.pillPadding
                y: root.showingProgress ? 10 : (parent.height - height) / 2
                source: root.icon
                isMask: true
                color: "#FFFFFF"
                visible: valid
            }

            // Include the display or player name in the accessible status.
            Text {
                id: additional
                objectName: "osdAdditionalText"
                text: root.osdAdditionalText
                textFormat: Text.PlainText
                visible: false
            }

            Rectangle {
                id: track
                objectName: "osdTrack"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: glyph.bottom
                anchors.topMargin: 8
                width: root.trackWidth
                height: root.trackHeight
                radius: 0
                color: "#E6E6E6"
                visible: root.showingProgress

                Rectangle {
                    objectName: "osdFill"
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: Math.round(parent.height * root.fraction)
                    radius: 0
                    color: root.number > 100 ? Tokens.statusCaution : ShellTokens.accent
                    Behavior on height {
                        enabled: root.shownWindow
                        NumberAnimation { duration: ShellTokens.durationFaster; easing: Motion.pointToPoint }
                    }
                }
            }

            Text {
                id: valueText
                objectName: "osdValueText"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: track.bottom
                anchors.topMargin: 8
                text: String(Math.round(root.number))
                font.family: Tokens.caption.family
                font.pixelSize: 13
                font.features: ({ "tnum": 1 })
                color: root.number > 100 ? Tokens.statusCaution : "#FFFFFF"
                textFormat: Text.PlainText
                visible: root.showingProgress
            }

            Text {
                id: label
                objectName: "osdLabel"
                anchors.left: parent.left
                anchors.leftMargin: root.pillPadding + (glyph.visible ? glyph.width + root.gap : 0)
                anchors.right: parent.right
                anchors.rightMargin: root.pillPadding
                anchors.verticalCenter: parent.verticalCenter
                text: root.showingProgress ? "" : String(root.osdValue ?? "")
                font: Tokens.body
                color: "#FFFFFF"
                elide: Text.ElideRight
                textFormat: Text.PlainText
                visible: !root.showingProgress
            }
        }
    }

    // previous, play or pause, next
    component MediaButton: Item {
        id: button
        property string iconName
        property string label
        signal clicked()

        Layout.preferredWidth: root.mediaButtonSize
        Layout.preferredHeight: root.mediaButtonSize
        Layout.alignment: Qt.AlignVCenter
        opacity: enabled ? 1 : 0.4
        activeFocusOnTab: true

        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: if (enabled) clicked()

        Rectangle {
            anchors.fill: parent
            radius: 0
            color: mouse.pressed ? Qt.alpha(ShellTokens.accent, 0.65)
                : mouse.containsMouse ? Qt.alpha(ShellTokens.accent, 0.35) : "transparent"
            Behavior on color { ColorAnimation { duration: ShellTokens.durationFaster } }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: 16
            height: 16
            source: button.iconName
            isMask: true
            color: "#FFFFFF"
            scale: mouse.pressed ? ShellTokens.pressScale : 1
            Behavior on scale { NumberAnimation { duration: ShellTokens.durationFaster } }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: button.enabled
            onClicked: button.clicked()
        }
    }
}
