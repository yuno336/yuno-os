import QtQuick
import org.kde.kirigami as Kirigami
import org.yuno.ui
import org.yuno.shell

import ".."
import "../start"

FocusScope {
    id: view
    Rectangle { anchors.fill: parent; z: -1; color: Tokens.night ? "#1F1F1F" : "#f3f3f3" }

    signal requestClose()
    signal requestSearch(string text)
    property string pendingText: ""
    property var backend: null
    property alias railExpanded: rail.expanded

    readonly property int listWidth: Math.max(0, width - rail.railWidth)

    function reset() {
        rail.expanded = false
        if (list.item) {
            list.item.reset()
            list.item.forceActiveFocus()
        }
    }

    function showMenu(id, globalPoint) {
        const p = view.mapFromGlobal(globalPoint.x, globalPoint.y)
        appMenu.openFor(id, false, p)
    }

    function cycle(step) {
        const chain = [list.item].concat(rail.focusItems()).filter(i => i)
        let i = chain.findIndex(it => it.activeFocus)
        i = (i + step + chain.length) % chain.length
        chain[i].forceActiveFocus(Qt.TabFocusReason)
    }
    Keys.onTabPressed: cycle(1)
    Keys.onBacktabPressed: cycle(-1)

    AppMenu {
        id: appMenu
        backend: view.backend
    }
    // the list of apps, after the rail
    Loader {
        id: list
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left; leftMargin: rail.railWidth }
        width: view.listWidth
        focus: true
        sourceComponent: AllAppsView {
            objectName: "allApps"
            anchors { fill: parent; topMargin: 8; bottomMargin: 8 }
            backend: view.backend
            viewKind: "list"
            square: true
            focus: true
            listHeader: recentHeader
            onMenuRequested: (app, at) => view.showMenu(app.favoriteId, at)
        }
    }

    // above the letters: what was added lately, and the most used apps
    Component {
        id: recentHeader
        Column {
            width: ListView.view ? ListView.view.width - 12 : view.listWidth
            readonly property var newApps: view.backend && ShellSettings.startRecentApps ? view.backend.newApps : null
            readonly property var mostUsed: view.backend && ShellSettings.startMostUsed ? view.backend.mostUsedApps : null

            component Heading: Text {
                leftPadding: 14
                height: 36
                verticalAlignment: Text.AlignVCenter
                font: Tokens.bodyStrong
                color: ShellTokens.text
            }
            component AppRow: Item {
                id: r
                property string name: ""
                property var iconSource: ""
                signal activated()
                width: parent ? parent.width : 0
                height: 40
                Rectangle {
                    anchors.fill: parent
                    color: rowMouse.pressed ? ShellTokens.pressFill : rowMouse.containsMouse ? ShellTokens.hoverFill : "transparent"
                }
                Kirigami.Icon {
                    id: rowIcon
                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    width: 24
                    height: 24
                    source: r.iconSource
                }
                Text {
                    anchors { left: rowIcon.right; leftMargin: 14; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    text: r.name
                    font: Tokens.body
                    color: ShellTokens.text
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: r.activated()
                }
            }

            Heading {
                visible: newRepeater.count > 0
                text: i18ndc("yuno_shell_start", "section of Start", "Recently added")
            }
            Repeater {
                id: newRepeater
                model: parent.newApps
                delegate: AppRow {
                    required property var model
                    objectName: "recentlyAddedRow"
                    visible: index < 3
                    height: visible ? 40 : 0
                    required property int index
                    name: model.name || ""
                    iconSource: model.iconName || ""
                    onActivated: view.backend.launch(model.desktopId)
                }
            }
            Heading {
                visible: usedRepeater.count > 0
                text: i18nd("yuno_shell_start", "Most used")
            }
            Repeater {
                id: usedRepeater
                model: parent.mostUsed
                delegate: AppRow {
                    required property var model
                    required property int index
                    objectName: "mostUsedRow"
                    visible: index < 5
                    height: visible ? 40 : 0
                    name: model.display || ""
                    iconSource: model.decoration || ""
                    onActivated: view.backend.trigger(view.backend.mostUsedApps, index)
                }
            }
        }
    }

    StartRail {
        id: rail
        objectName: "startRail"
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        backend: view.backend
        z: 5
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape && rail.expanded) {
            rail.expanded = false
            event.accepted = true
        }
    }
}
