import QtQuick
import QtQuick.Controls
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.yuno.ui

T.MenuItem {
    id: item

    // keys that do the same, shown on the right: "Alt+F4"
    property string shortcutText: ""
    readonly property bool hasIcon: icon.name !== "" || icon.source.toString() !== ""

    readonly property bool radio: autoExclusive || (action !== null && action.ActionGroup.group !== null && action.ActionGroup.group.exclusive)
    readonly property color ink: enabled ? "#FFFFFF" : "#707070"
    implicitWidth: Math.max(198, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Tokens.sizeMenuItem
    leftPadding: 10
    rightPadding: 10
    font.pixelSize: 12
    icon.width: Tokens.sizeIconMenu
    icon.height: Tokens.sizeIconMenu

    contentItem: Item {
        implicitWidth: 24 + label.implicitWidth + (keys.visible ? keys.implicitWidth + 16 : 0) + (arrow.visible ? 24 : 0)
        implicitHeight: item.implicitHeight
        Kirigami.Icon {
            anchors.verticalCenter: parent.verticalCenter
            width: Tokens.sizeIconMenu
            height: width
            visible: item.hasIcon && !item.checkable
            source: item.icon.name !== "" ? item.icon.name : item.icon.source
            opacity: item.enabled ? 1 : 0.4
        }
        Canvas {
            width: 16
            height: 16
            anchors.verticalCenter: parent.verticalCenter
            visible: item.checkable && item.checked
            opacity: item.enabled ? 1 : 0.4
            property bool dot: item.radio
            onDotChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.beginPath()
                if (dot) {
                    ctx.fillStyle = "white"
                    ctx.arc(8, 8, 3, 0, 2 * Math.PI)
                    ctx.fill()
                } else {
                    ctx.strokeStyle = "white"
                    ctx.moveTo(3, 8.5)
                    ctx.lineTo(6.5, 12)
                    ctx.lineTo(13.5, 4.5)
                    ctx.stroke()
                }
            }
        }
        Text {
            id: label
            x: 24
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, keys.x - x - (keys.visible ? 16 : 0))
            text: item.text
            font: item.font
            color: item.ink
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
        Text {
            id: keys
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: arrow.visible ? 24 : 0
            visible: item.shortcutText !== ""
            text: item.shortcutText
            font: item.font
            color: item.ink
            textFormat: Text.PlainText
        }
        Canvas {
            id: arrow
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            width: 16
            height: 16
            visible: item.subMenu !== null
            opacity: item.enabled ? 1 : 0.4
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.beginPath()
                ctx.strokeStyle = "white"
                ctx.moveTo(5.5, 1.5)
                ctx.lineTo(11.5, 7.5)
                ctx.lineTo(5.5, 13.5)
                ctx.stroke()
            }
        }
    }

    background: Rectangle {
        radius: 0
        color: item.enabled && (item.down || item.highlighted || item.hovered) ? "#414141" : "transparent"
    }
}
