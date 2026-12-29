import QtQuick
import QtQuick.Controls as Controls
import org.yuno.shell
import org.yuno.ui

Controls.AbstractButton {
    id: control
    property bool link: false
    property bool hoverOutline: true
    property bool accentBackground: false
    property color fill: link ? "transparent" : hovered ? Tokens.fillControlHoverSolid : Tokens.fillControlSolid
    readonly property color foreground: accentBackground ? ShellTokens.textOnAccent
        : link && !hovered ? Tokens.accentText : ShellTokens.text
    property int alignment: link ? Text.AlignLeft : Text.AlignHCenter
    implicitWidth: label.implicitWidth + (link ? 0 : 24)
    implicitHeight: 32
    hoverEnabled: true
    opacity: enabled ? 1 : 0.5
    background: Rectangle {
        color: control.fill
        border.width: control.visualFocus || (control.hoverOutline && !control.link && control.hovered) ? 1 : 0
        border.color: control.accentBackground ? ShellTokens.textOnAccent : ShellTokens.textSecondary
        Rectangle { anchors.fill: parent; color: control.down && !control.accentBackground ? ShellTokens.pressFill : "transparent" }
    }
    contentItem: Text {
        id: label
        text: control.text
        textFormat: Text.PlainText
        font.pixelSize: 14
        font.underline: control.link && control.hovered
        color: control.foreground
        horizontalAlignment: control.alignment
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
