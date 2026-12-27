// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.yuno.settings

FocusScope {
    id: home

    // [{ target, name, summary, icon }] from the layout
    property var tiles: typeof categories !== "undefined" ? categories.tiles : []
    // Enter on the search text: the results page
    signal searchRequested(string text)

    readonly property real margin: width >= 1200 ? 40 : 24
    readonly property real contentWidth: Math.min(1350, width - 2 * margin)
    readonly property int tileColumns: Math.max(1, Math.min(5, Math.floor(contentWidth / 248)))

    Accessible.role: Accessible.Pane
    Accessible.name: i18nc("@title the launch screen of Settings", "Home")

    function focusSearch(text) { search.startTyping(text) }

    // Prefer the corresponding settings page when present on this PC.
    readonly property var shortcuts: [
        { id: "system", name: i18n("System"), summary: i18n("Display, sound, notifications, power"), page: "system/display" },
        { id: "devices", name: i18n("Devices"), summary: i18n("Bluetooth, printers, mouse"), page: "devices/bluetooth" },
        { id: "devices/phone", name: i18n("Phone"), summary: i18n("Link your phone"), page: "devices" },
        { id: "network", name: i18n("Network & Internet"), summary: i18n("Wi-Fi, airplane mode, VPN"), page: "" },
        { id: "personalization", name: i18n("Personalization"), summary: i18n("Background, lock screen, colors"), page: "personalization/background" },
        { id: "apps", name: i18n("Apps"), summary: i18n("Uninstall, defaults, optional features"), page: "apps/installed" },
        { id: "accounts", name: i18n("Accounts"), summary: i18n("Your accounts, email, sync, family"), page: "" },
        { id: "time", name: i18n("Time & Language"), summary: i18n("Speech, region, date"), page: "time/date-time" },
        { id: "gaming", name: i18n("Gaming"), summary: i18n("Game mode, captures, controllers"), page: "gaming/game-mode" },
        { id: "accessibility", name: i18n("Ease of Access"), summary: i18n("Screen reader, magnifier, contrast"), page: "accessibility/text-size" },
        { id: "privacy/file-search", name: i18n("Search"), summary: i18n("Find my files, permissions"), page: "privacy" },
        { id: "privacy", name: i18n("Privacy"), summary: i18n("Location, camera, microphone"), page: "privacy/location" },
        { id: "update", name: i18n("Update & Security"), summary: i18n("Yuno Update, recovery, backup"), page: "update/yuno-update" }
    ]
    readonly property var entries: shortcuts.map(item => {
        const tile = tiles.find(t => t.target === item.id)
        const primary = item.id.includes("/") ? item.id : item.page
        return { name: item.name, summary: item.summary, glyph: item.id,
                 target: primary && Router.isAvailable(primary) ? primary : tile ? tile.target : item.id.split("/")[0] }
    })

    // Arrow keys in the tile grid: left/right along the reading order,
    // up/down by a row; at the top, Up goes back to the search.
    function moveTile(index, dx, dy) {
        let next = index + dx + dy * tileColumns
        if (dy < 0 && next < 0) {
            search.forceActiveFocus()
            return
        }
        next = Math.max(0, Math.min(tileRepeater.count - 1, next))
        const item = tileRepeater.itemAt(next)
        if (item)
            item.forceActiveFocus(Qt.TabFocusReason)
    }

    // a printable key that nothing else took starts a search
    Keys.onPressed: (event) => {
        if (event.text.length === 1 && event.text.trim().length === 1
                && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            search.startTyping(event.text)
            event.accepted = true
        }
    }

    Flickable {
        id: flick
        WheelScroll { target: flick }
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight + 112
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        T.ScrollBar.vertical: ThinScrollBar {}

        ColumnLayout {
            id: column
            x: Math.round((home.width - width) / 2)
            y: 56
            width: home.contentWidth
            spacing: 0

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: i18n("Yuno Settings")
                font.family: "Inter"
                font.pixelSize: 25
                font.weight: Font.Light
                color: Theme.text
            }

            SearchField {
                id: search
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 34
                Layout.preferredWidth: Math.min(336, column.width)
                focus: true
                onShowAllResults: (text) => home.searchRequested(text)
                KeyNavigation.down: tileRepeater.count > 0 ? tileRepeater.itemAt(0) : null
            }

            // --- tiles ----------------------------------------------------
            GridLayout {
                id: grid
                Layout.fillWidth: true
                Layout.topMargin: 46
                columns: home.tileColumns
                columnSpacing: 0
                rowSpacing: 17
                readonly property real cellWidth: (width - (columns - 1) * columnSpacing) / columns

                Repeater {
                    id: tileRepeater
                    model: home.entries
                    delegate: CategoryTile {
                        required property var modelData
                        required property int index
                        Layout.preferredWidth: grid.cellWidth
                        onActiveFocusChanged: {
                            if (!activeFocus) return
                            const top = mapToItem(column, 0, 0).y + column.y
                            flick.contentY = Math.max(0, Math.min(top, Math.max(flick.contentY, top + height - flick.height)))
                        }
                        Layout.fillWidth: true
                        entry: modelData
                        tileIndex: index
                        onMoveRequested: (i, dx, dy) => home.moveTile(i, dx, dy)
                    }
                }
            }
        }
    }
}
