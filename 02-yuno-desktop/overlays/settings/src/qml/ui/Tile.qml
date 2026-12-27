// SPDX-License-Identifier: GPL-3.0-or-later
// A category tile of the launch screen: a 40 px glyph, the name and a
// one-line summary ("Display, sound, notifications, power"). On hover
// it lifts by 2 px; pressed, it gives a little. In the Windows 10 look
// it is flat: nothing drawn at rest, a plain outline under the pointer,
// a soft fill when pressed, and it neither lifts nor shrinks.
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.yuno.settings

T.AbstractButton {
    id: tile

    property string title
    property string summary
    property string iconName
    property string iconFallback
    // a page or category id; empty: the launch screen handles clicked()
    property string target
    // for the gallery: "hover", "pressed" or "focus" shown at rest
    property string previewState: ""

    readonly property bool showHover: enabled && (hovered || previewState === "hover")
    readonly property bool showPressed: enabled && (down || previewState === "pressed")

    implicitWidth: Theme.tileMinWidth
    implicitHeight: Theme.tileMinHeight
    padding: Theme.s5
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus

    Accessible.role: Accessible.Button
    Accessible.name: title
    Accessible.description: summary

    Keys.onReturnPressed: tile.clicked()
    Keys.onEnterPressed: tile.clicked()
    onClicked: if (target !== "") Router.navigate(target)

    // drawn flat (Theme.windows10)
    readonly property bool flat: Theme.windows10

    background: Item {
        Rectangle {
            objectName: "tileFill"
            anchors.fill: parent
            radius: Theme.radiusOverlay
            color: tile.showPressed ? Theme.cardPressed : tile.showHover ? Theme.cardHover : "transparent"
            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
        }
        FocusRing {
            shown: tile.visualFocus || tile.previewState === "focus"
            radius: Theme.radiusOverlay
        }
    }

    contentItem: RowLayout {
        spacing: Theme.s4
        SettingsIcon {
            source: tile.iconName
            fallback: tile.iconFallback
            Layout.preferredWidth: Theme.tileIconSize
            Layout.preferredHeight: Theme.tileIconSize
            Layout.alignment: Qt.AlignVCenter
            opacity: tile.enabled ? 1 : 0.4
        }
        ColumnLayout {
            spacing: Theme.s1
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            Text {
                Layout.fillWidth: true
                text: tile.title
                font: Theme.tileTitle
                horizontalAlignment: Text.AlignLeft
                color: tile.enabled ? Theme.text : Theme.textDisabled
                elide: Text.ElideRight
                Accessible.ignored: true
            }
            Text {
                Layout.fillWidth: true
                text: tile.summary
                font: Theme.caption
                horizontalAlignment: Text.AlignLeft
                color: tile.enabled ? Theme.textSecondary : Theme.textDisabled
                elide: Text.ElideRight
                maximumLineCount: 1
                Accessible.ignored: true
            }
        }
    }
}
