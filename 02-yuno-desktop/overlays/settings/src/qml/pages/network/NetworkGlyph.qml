// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.yuno.settings

Item {
    id: glyph
    property string kind: "wifi"
    property int bars: 4
    property bool locked: false
    property color color: Theme.text
    property color dimColor: Qt.alpha(color, 0.25)
    property real size: 20

    implicitWidth: size
    implicitHeight: size
    Accessible.ignored: true

    readonly property string asset: {
        switch (kind) {
        case "wifi": return bars <= 0 ? "wifi-off" : bars < 3 ? "wifi-one" : bars === 3 ? "wifi-two" : "wifi-three"
        case "ethernet": return "ethernet-connected"
        case "vpn": return "network-vpn"
        case "hotspot": return "network-hotspot"
        case "airplane": return "network-flight"
        default: return "network-off"
        }
    }
    Kirigami.Icon {
        anchors.fill: parent
        source: "file:///usr/share/yuno/glyphs/" + glyph.asset + ".svg"
        isMask: true
        color: glyph.kind === "none" ? glyph.dimColor : glyph.color
    }
    Kirigami.Icon {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: 9
        height: width
        visible: glyph.locked && glyph.kind === "wifi"
        source: "file:///usr/share/yuno/glyphs/personalization-lock-screen.svg"
        isMask: true
        color: glyph.kind === "none" ? glyph.dimColor : glyph.color
    }
}
