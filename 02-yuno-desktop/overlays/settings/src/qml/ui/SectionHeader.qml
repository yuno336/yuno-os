// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts

Text {
    id: header

    // the first header of a page sits right under the page title
    property bool first: false

    Layout.fillWidth: true
    topPadding: first ? 0 : Theme.sectionHeaderTop - Theme.cardSpacing
    bottomPadding: Theme.sectionHeaderBottom - Theme.cardSpacing
    font: Theme.subtitle
    horizontalAlignment: Text.AlignLeft
    color: Theme.text
    wrapMode: Text.Wrap
    lineHeightMode: Text.FixedHeight
    lineHeight: Theme.subtitleLineHeight
    Accessible.role: Accessible.Heading
    Accessible.name: text
}
