/*
 * SPDX-FileCopyrightText: 2026 yuno-os
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

#pragma once

#include "dolphin_export.h"

#include <QList>

// Sizes of the title row of Files (Windows 10 exact pixel proportions).
namespace Yuno::Title
{
namespace Metrics
{
constexpr int rowHeight = 27;
constexpr int tabHeight = 24; // tabs sit on the bottom of the 27 px row
constexpr int leftMargin = 4;
constexpr int tabMaxWidth = 240;
constexpr int tabMinWidth = 112;
constexpr int tabFoot = 0; // square Windows 10 tabs, no curved feet
constexpr int tabPadding = 8; // inside the tab body, left of the icon
constexpr int tabIconSize = 16;
constexpr int tabIconGap = 6;
constexpr int closeHit = 20;
constexpr int closeGlyph = 8; // the cross in the close button
constexpr int closeMargin = 4; // right of the close button
constexpr int tabTopRadius = 0; // sharp 0 px Windows 10 corners
constexpr int newTabSize = 24;
constexpr int newTabGap = 2;
constexpr int captionWidth = 46;
constexpr int captionGlyph = 10;
constexpr int minDragSpace = 46; // always left for moving the window
constexpr int dividerHeight = 14;
constexpr int dropLineHeight = 2;
constexpr int progressRing = 18;
constexpr int snapLayoutsDelayMs = 400;
}

DOLPHIN_EXPORT int preferredTabWidth(int textWidth);

DOLPHIN_EXPORT int textWidthFor(int tabWidth);

struct TabStripLayout {
    QList<int> widths;
    bool scrolls = false;
    int total() const
    {
        int sum = 0;
        for (int w : widths) {
            sum += w;
        }
        return sum;
    }
};

DOLPHIN_EXPORT TabStripLayout layoutTabs(const QList<int> &textWidths, int available);

}
