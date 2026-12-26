// Yuno OS - Plasma 6.3 KSplash screen (pure QML, zero C++ plugin deps).
// Matches Yuno Night palette (#0E0A17 -> #1A1028, #7B3CFF violet glow) + YUNO 2x2 mark.
import QtQuick

Item {
    id: root
    property int stage: 0

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0E0A17" }
            GradientStop { position: 1.0; color: "#1A1028" }
        }
    }

    // Subtle violet ambient glow behind emblem
    Rectangle {
        id: glowRing
        width: 240
        height: 240
        radius: 120
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -20
        color: "transparent"
        border.color: "#7B3CFF"
        border.width: 2
        opacity: 0.18
        scale: 0.92

        SequentialAnimation on scale {
            loops: Animation.Infinite
            NumberAnimation { to: 1.08; duration: 1400; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.92; duration: 1400; easing.type: Easing.InOutSine }
        }
        SequentialAnimation on opacity {
            loops: Animation.Infinite
            NumberAnimation { to: 0.45; duration: 1400; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.18; duration: 1400; easing.type: Easing.InOutSine }
        }
    }

    Image {
        id: emblem
        source: "yuno-splash-logo.png"
        width: 128
        height: 128
        fillMode: Image.PreserveAspectFit
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -20
        opacity: 0
        scale: 0.88

        NumberAnimation on opacity { to: 1.0; duration: 420; easing.type: Easing.OutCubic; running: true }
        NumberAnimation on scale { to: 1.0; duration: 520; easing.type: Easing.OutQuint; running: true }
    }

    // Thin violet progress bar matching Yuno Night tokens
    Rectangle {
        id: track
        width: 160
        height: 3
        radius: 1.5
        color: "#2A2438"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: emblem.bottom
        anchors.topMargin: 36

        Rectangle {
            height: parent.height
            radius: 1.5
            color: "#7B3CFF"
            width: Math.max(24, Math.min(parent.width, (root.stage / 6.0) * parent.width))
            Behavior on width {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
        }
    }
}
