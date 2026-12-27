// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.yuno.settings

FocusScope {
    id: pane

    // "expanded" or "compact"
    property string mode: "expanded"
    property var model: typeof categories !== "undefined" ? categories : null
    readonly property bool compact: mode === "compact"
    // "home" or a category id
    readonly property string currentId: Router.atHome ? "home" : Router.categoryId
    readonly property alias searchField: search

    // Enter on the search text, and the compact pane's search icon
    signal searchRequested(string text)
    signal expandRequested()
    // an item was chosen (the overlay pane closes then)
    signal navigated()
    signal homeRequested()

    Rectangle { anchors.fill: parent; color: Theme.paneSolid; z: -1 }
    readonly property int row: model && !Router.atHome ? model.categoryOf(currentId) : -1
    readonly property var category: row >= 0 ? model.index(row, 0) : null
    readonly property string heading: category ? model.data(category, Qt.UserRole + 2) : i18n("Search")

    implicitWidth: compact ? 56 : 300

    Accessible.role: Accessible.Pane
    Accessible.name: i18nc("@title the list of categories", "Navigation")

    function focusSearch(text) {
        if (compact)
            expandRequested()
        else
            search.startTyping(text)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: Theme.s3
        spacing: Theme.s3

        NavButton {
            Layout.fillWidth: true
            label: i18n("Home")
            iconName: "go-home-symbolic"
            iconFallback: "go-home"
            onClicked: {
                pane.homeRequested()
                Router.goHome()
                pane.navigated()
            }
        }
        SearchField {
            id: search
            visible: !pane.compact
            compact: true
            Layout.fillWidth: true
            Layout.leftMargin: Theme.s4
            Layout.rightMargin: Theme.s4
            Layout.bottomMargin: Theme.s2
            onShowAllResults: (text) => pane.searchRequested(text)
            onChosen: pane.navigated()
            KeyNavigation.down: list
        }

        NavButton {
            id: searchButton
            visible: pane.compact
            Layout.fillWidth: true
            label: i18n("Find a setting")
            glyph: "search"
            onClicked: pane.expandRequested()
            KeyNavigation.down: list
        }

        Text {
            visible: !pane.compact
            Layout.leftMargin: 16
            Layout.bottomMargin: 12
            text: pane.heading
            font: Theme.bodyStrong
            color: Theme.text
        }

        ListView {
            id: list
            WheelScroll { target: list }
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 0
            activeFocusOnTab: true
            keyNavigationEnabled: true
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: {
                for (let i = 0; i < entries.length; ++i) {
                    if (entries[i].id === Router.route)
                        return i
                }
                return -1
            }
            T.ScrollBar.vertical: ThinScrollBar {}
            Accessible.role: Accessible.List
            Accessible.name: i18nc("@title the list of categories", "Categories")

            // PagesRole contains only pages supported by this computer.
            readonly property var entries: {
                if (!pane.category)
                    return []
                // Re-read PagesRole when hardware availability changes.
                void pane.model.tiles
                const pages = pane.model.data(pane.category, Qt.UserRole + 7)
                const landing = pane.model.data(pane.category, Qt.UserRole + 5)
                if (!landing)
                    return pages
                const name = pane.currentId === "network" ? i18n("Status") : i18n("Overview")
                return [{ id: pane.currentId, name: name, icon: pane.model.data(pane.category, Qt.UserRole + 3) }].concat(pages)
            }
            model: entries
            delegate: NavButton {
                required property var modelData
                readonly property string itemId: modelData.id
                width: ListView.view.width
                label: modelData.name
                iconName: modelData.icon
                iconFallback: "preferences-system"
                selected: Router.route === itemId
                onClicked: {
                    Router.navigate(itemId)
                    pane.navigated()
                }
            }

            // the pill: one for the list, it slides from item to item
            Rectangle {
                color: Theme.accent
                id: pill
                objectName: "navPill"
                parent: list.contentItem
                z: 2
                x: 0
                width: 4
                readonly property Item target: list.currentItem
                height: 24
                visible: target !== null
                y: target ? target.y + (target.height - height) / 2 : 0
                Behavior on y {
                    enabled: pill.visible
                    NumberAnimation { duration: Theme.durationNormal; easing.type: Theme.easingEnter }
                }
            }
        }
    }

    // One item of the pane: 40 high, 6 px in from both sides, radius 6,
    // a 20 px glyph and the name (the name as a tooltip when compact).
    component NavButton: T.AbstractButton {
        id: button
        property string label
        property string iconName
        property string iconFallback
        property string glyph
        property bool selected: false

        implicitHeight: 40
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        leftInset: 0
        rightInset: 0
        Accessible.role: Accessible.PageTab
        Accessible.name: label
        Accessible.selected: selected
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        ToolTip {
            // beside the narrow list, not over the entry above
            x: button.width + 4
            y: Math.round((button.height - height) / 2)
            visible: pane.compact && button.hovered
            text: button.label
        }

        background: Item {
            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusControl
                color: button.down ? Theme.subtlePressed
                     : button.selected && !Theme.windows10 ? Theme.subtleHover
                     : button.hovered ? "#353535" : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.durationFaster } }
            }
            FocusRing { shown: button.visualFocus }
        }
        contentItem: Item {
            Kirigami.Icon {
                id: icon
                visible: button.glyph === ""
                x: pane.compact ? (parent.width - width) / 2 : Theme.s4
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.iconSize
                height: Theme.iconSize
                source: button.iconName
                fallback: button.iconFallback
            }
            Glyph {
                visible: button.glyph !== ""
                name: button.glyph
                size: 16
                x: pane.compact ? (parent.width - width) / 2 : Theme.s4 + 2
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.text
            }
            Text {
                visible: !pane.compact
                x: Theme.s4 + Theme.iconSize + Theme.s4
                width: parent.width - x - Theme.s3
                anchors.verticalCenter: parent.verticalCenter
                text: button.label
                font: Theme.body
                color: Theme.text
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignLeft
                Accessible.ignored: true
            }
        }
    }
}
