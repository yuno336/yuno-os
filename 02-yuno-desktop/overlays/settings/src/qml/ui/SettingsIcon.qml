// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: root

    property var source: ""
    property string fallback: ""
    property color glyphColor: Theme.textSecondary
    property color themeColor: Theme.text
    readonly property string prefix: "org.yuno.settings-"
    readonly property string key: source === "org.yuno.settings" ? "advanced"
                                  : String(source).startsWith(prefix)
                                  ? String(source).slice(prefix.length) : ""

    readonly property string nativeGlyph: ({
        "audio-volume-high": "volume-high",
        "audio-volume-medium": "volume-medium",
        "audio-speakers-symbolic": "volume-high",
        "org.yuno.settings-sound-devices": "system-sound-devices",
        "org.yuno.settings-volume-mixer": "system-volume-mixer",
        "org.yuno.settings-ethernet": "ethernet-connected",
        "org.yuno.settings-wifi": "wifi-three"
    })[String(source)] || ""

    implicitWidth: Theme.iconSize
    implicitHeight: Theme.iconSize

    Loader {
        anchors.fill: parent
        sourceComponent: root.nativeGlyph !== "" ? nativeIcon : root.key !== "" ? outline : themed
    }
    Component {
        id: nativeIcon
        Kirigami.Icon {
            source: "file:///usr/share/yuno/glyphs/" + root.nativeGlyph + ".svg"
            isMask: true
            color: root.glyphColor
        }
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
