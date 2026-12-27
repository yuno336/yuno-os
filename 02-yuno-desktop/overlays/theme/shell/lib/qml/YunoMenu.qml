import QtQuick
import QtQuick.Templates as T
import org.yuno.ui
import org.yuno.shell

T.Menu {
    id: menu

    popupType: T.Popup.Window
    padding: Tokens.sizeMenuPadding
    topPadding: 4
    bottomPadding: 4
    margins: 0
    overlap: 4
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            contentWidth + leftPadding + rightPadding, 200)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             contentHeight + topPadding + bottomPadding)

    delegate: YunoMenuItem {}

    contentItem: ListView {
        implicitHeight: contentHeight
        implicitWidth: {
            let w = 0
            for (let i = 0; i < count; ++i) {
                const item = itemAtIndex(i)
                if (item)
                    w = Math.max(w, item.implicitWidth)
            }
            return w
        }
        model: menu.contentModel
        interactive: Window.window ? contentHeight + menu.topPadding + menu.bottomPadding > Window.window.height : false
        clip: true
        currentIndex: menu.currentIndex
        keyNavigationEnabled: true
    }

    background: Rectangle {
        implicitWidth: 200
        implicitHeight: Tokens.sizeMenuItem
        radius: 0
        color: "#2B2B2B"
        border.color: "#606060"
        border.width: 1
    }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: ShellTokens.durationFaster }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: ShellTokens.durationFaster }
    }
}
