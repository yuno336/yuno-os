// Yuno OS - Plasma 6.3 KSplash screen (pure QML, zero C++ plugin deps).
// Yuno Night splash
import QtQuick

Item {
    id: root
    property int stage: 0

    Rectangle {
        anchors.fill: parent
        color: "#000000"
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

    // Thin blue progress bar matching Yuno Night tokens
    Rectangle {
        id: track
        width: 160
        height: 3
        radius: 0
        color: "#2B2B2B"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: emblem.bottom
        anchors.topMargin: 36

        Rectangle {
            height: parent.height
            radius: 0
            color: "#0078D7"
            width: Math.max(24, Math.min(parent.width, (root.stage / 6.0) * parent.width))
            Behavior on width {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
        }
    }
}
