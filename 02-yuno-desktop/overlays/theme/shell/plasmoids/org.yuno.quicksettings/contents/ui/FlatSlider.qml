import QtQuick
import QtQuick.Controls as Controls

Controls.Slider {
    id: slider
    property bool inactive: false
    padding: 0
    implicitHeight: 32
    to: 100
    stepSize: 1
    snapMode: Controls.Slider.SnapAlways
    background: Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: slider.width
        height: 2
        color: "#888888"
        Rectangle { width: parent.width * slider.visualPosition; height: 2; color: slider.inactive ? "#AAAAAA" : "#0078D7" }
    }
    handle: Rectangle {
        x: Math.round(slider.visualPosition * (slider.width - width))
        y: (slider.height - height) / 2
        width: 8
        height: 24
        radius: 4
        color: slider.inactive ? "#888888" : slider.pressed || slider.visualFocus ? "white" : "#0078D7"
    }
}
