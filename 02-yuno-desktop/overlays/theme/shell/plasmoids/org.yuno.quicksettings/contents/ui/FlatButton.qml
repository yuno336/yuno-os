import QtQuick
import QtQuick.Controls as Controls

Controls.AbstractButton {
    id: control
    property bool link: false
    property bool hoverOutline: true
    property color fill: link ? "transparent" : "#38FFFFFF"
    property int alignment: link ? Text.AlignLeft : Text.AlignHCenter
    implicitWidth: label.implicitWidth + (link ? 0 : 24)
    implicitHeight: 32
    hoverEnabled: true
    opacity: enabled ? 1 : 0.5
    background: Rectangle {
        color: control.fill
        border.width: control.visualFocus || (control.hoverOutline && !control.link && control.hovered) ? 1 : 0
        border.color: "#99FFFFFF"
        Rectangle { anchors.fill: parent; color: control.down ? "#30FFFFFF" : "transparent" }
    }
    contentItem: Text {
        id: label
        text: control.text
        textFormat: Text.PlainText
        font.pixelSize: 14
        font.underline: control.link && control.hovered
        color: control.link && !control.hovered ? "#A6D8FF" : "white"
        horizontalAlignment: control.alignment
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
