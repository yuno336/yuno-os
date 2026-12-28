// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import QtQuick.Templates as T
import org.yuno.settings

T.AbstractButton {
    id: tile
    property var entry: ({})
    property int tileIndex: 0
    signal moveRequested(int index, int dx, int dy)
    implicitHeight: 88
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: entry.name || ""
    Accessible.description: entry.summary || ""
    onClicked: Router.navigate(entry.target)
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()
    background: Rectangle {
        color: tile.down ? Theme.control : tile.hovered ? Theme.cardHover : "transparent"
        border.width: tile.visualFocus ? 2 : 0
        border.color: Theme.text
    }
    contentItem: Item {
        Kirigami.Icon {
            x: 16
            y: 18
            source: tile.entry.glyph ? "file:///usr/share/yuno/glyphs/" + tile.entry.glyph + ".svg" : ""
            isMask: true
            width: 32
            height: 32
            color: Theme.accent
        }
        Column {
            x: 66
            y: 20
            width: parent.width - x - 12
            spacing: 3
            Text {
                width: parent.width
                text: tile.entry.name || ""
                color: Theme.text
                font: Theme.body
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: tile.entry.summary || ""
                color: Theme.textSecondary
                font: Theme.caption
                maximumLineCount: 2
                wrapMode: Text.Wrap
                elide: Text.ElideRight
            }
        }
    }

    Keys.onLeftPressed: moveRequested(tileIndex, LayoutMirroring.enabled ? 1 : -1, 0)
    Keys.onRightPressed: moveRequested(tileIndex, LayoutMirroring.enabled ? -1 : 1, 0)
    Keys.onUpPressed: moveRequested(tileIndex, 0, -1)
    Keys.onDownPressed: moveRequested(tileIndex, 0, 1)
}
