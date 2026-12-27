// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: root

    property var source: ""
    property string fallback: ""
    property color glyphColor: "#D4D4D4"
    property color themeColor: Theme.text
    readonly property string prefix: "org.yuno.settings-"
    readonly property string key: source === "org.yuno.settings" ? "advanced"
                                  : String(source).startsWith(prefix)
                                  ? String(source).slice(prefix.length) : ""

    implicitWidth: Theme.iconSize
    implicitHeight: Theme.iconSize

    Loader {
        anchors.fill: parent
        sourceComponent: root.key !== "" ? outline : themed
    }
    Component {
        id: outline
        Glyph {
            name: root.key
            size: Math.min(width, height)
            weight: 1
            color: root.glyphColor
        }
    }
    Component {
        id: themed
        Kirigami.Icon {
            source: root.source
            fallback: root.fallback
            color: root.themeColor
        }
    }
}
