import QtQuick
import QtQuick.Controls as Controls
import org.yuno.shell
import org.yuno.ui

Controls.Slider {
    id: slider
    property bool inactive: false
    readonly property color progressColor: Tokens.contrast(ShellTokens.accent, ShellTokens.acrylicSolid) >= 3
        ? ShellTokens.accent : Tokens.accentText
    padding: 0
    implicitHeight: 32
    to: 100
    stepSize: 1
    snapMode: Controls.Slider.SnapAlways
    background: Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: slider.width
        height: 2
        color: ShellTokens.textSecondary
        Rectangle {
            width: parent.width * slider.visualPosition
            height: parent.height
            color: slider.inactive ? ShellTokens.textSecondary : slider.progressColor
        }
    }
    handle: Rectangle {
        x: Math.round(slider.visualPosition * (slider.width - width))
        y: (slider.height - height) / 2
        width: 8
        height: 24
        radius: 4
        color: slider.inactive ? ShellTokens.textSecondary
            : slider.pressed || slider.visualFocus ? ShellTokens.text : slider.progressColor
        border.width: 1
        border.color: ShellTokens.acrylicSolid
    }
}
