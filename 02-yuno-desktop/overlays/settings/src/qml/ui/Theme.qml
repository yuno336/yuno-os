// SPDX-License-Identifier: GPL-3.0-or-later
pragma Singleton

import QtQuick
import org.kde.kirigami as Kirigami
import org.yuno.settings

QtObject {
    id: theme

    // The colour scheme of the application window. Kirigami.Theme sits on
    // this object itself: read through a child item it answers black.
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false

    readonly property var _scheme: readScheme(Kirigami.Theme.backgroundColor,
                                              Kirigami.Theme.textColor,
                                              Kirigami.Theme.highlightColor)
    // "night" or "day" pins the mode (the gallery, a preview card),
    // "" follows the colour scheme
    property string forceMode: ""
    readonly property bool night: forceMode === "night" ? true
                                : forceMode === "day" ? false : _scheme.night
    readonly property bool day: !night
    // A colour picked by hand for a preview; "" follows the scheme.
    property color forceAccent: "transparent"
    readonly property AppearanceSettings _appearance: AppearanceSettings {}

    // --- accent -------------------------------------------------------
    readonly property color accent: forceAccent.a > 0 ? forceAccent : _appearance.accentColor
    readonly property bool defaultAccent: Qt.colorEqual(accent, "#0078D7")
    readonly property var _accent: defaultAccent ? (night ? _nightAccent : _dayAccent)
                                                 : deriveAccent(accent, night)
    readonly property var _nightAccent: ({ hover: "#1683da", pressed: "#005a9e", text: "#00a4ef", disabled: "#254660", onAccent: "#ffffff" })
    readonly property var _dayAccent: ({ hover: "#106ebe", pressed: "#005a9e", text: "#0067c0", disabled: "#99c8ed", onAccent: "#ffffff" })
    readonly property color accentHover: _accent.hover
    readonly property color accentPressed: _accent.pressed
    // links and accent text on the page
    readonly property color accentText: _accent.text
    readonly property color accentDisabled: _accent.disabled
    readonly property color textOnAccent: _accent.onAccent
    // The far end of the accent gradient (nav pill, toggles, focus glow):
    // the accent itself, so those read as one flat colour
    readonly property color accentGlowEnd: accent
    // the soft light around focused and primary things
    readonly property color glow: Qt.alpha(accent, night ? 0.22 : 0.14)

    // --- surfaces ------------------------------------------------------
    readonly property color backdrop: night ? "#000000" : "#ffffff"
    readonly property color backdropSolid: night ? "#000000" : "#ffffff"
    // nav pane and side areas
    readonly property color paneSolid: night ? "#1F1F1F" : "#f3f3f3"
    // the content area beside the nav pane (bg.layer)
    readonly property color layer: night ? "#000000" : "#ffffff"
    readonly property color layerSolid: night ? "#000000" : "#ffffff"
    // settings cards (bg.card, bg.card.hover; pressed one step back)
    readonly property color card: "transparent"
    readonly property color cardSolid: night ? "#000000" : "#ffffff"
    readonly property color cardHover: night ? "#1F1F1F" : "#e5e5e5"
    readonly property color cardPressed: night ? "#09ffffff" : "#f2f1f4"
    readonly property color cardBorder: "transparent"
    // the 1 px lit top edge of a card, Night only (Day has its shadow)
    readonly property color cardTopEdge: "transparent"
    // popups, combo lists, dialogs: the highest solid layer
    readonly property color flyout: night ? "#2B2B2B" : "#f9f9f9"
    readonly property color flyoutFooter: night ? "#2B2B2B" : "#eeeeee"
    // behind a dialog
    readonly property color smoke: night ? "#66000000" : "#4c17151c"

    // --- controls ------------------------------------------------------
    readonly property color control: night ? "#333333" : "#e1e1e1"
    readonly property color controlHover: night ? "#4D4D4D" : "#d4d4d4"
    readonly property color controlPressed: night ? "#0affffff" : "#f2f1f4"
    readonly property color controlDisabled: night ? "#1c1b20" : "#f2f1f4"
    readonly property color inputActive: night ? "#000000" : "#ffffff"
    readonly property color subtleHover: night ? "#1F1F1F" : "#e5e5e5"
    readonly property color subtlePressed: night ? "#0affffff" : "#0617151c"
    readonly property color subtleSelected: night ? "#17ffffff" : "#0f17151c"
    readonly property color strokeControl: night ? "#666666" : "#767676"
    readonly property color strokeControlBottom: night ? "#0affffff" : "#2917151c"
    // checkbox, radio, toggle and slider rails at rest: 3:1 on any layer
    readonly property color strokeStrong: night ? "#8b8893" : "#85828d"
    readonly property color strokeSurface: night ? "#17ffffff" : "#1a17151c"
    readonly property color divider: night ? "#14ffffff" : "#1417151c"

    // --- text ----------------------------------------------------------
    readonly property color text: night ? "#FFFFFF" : "#000000"
    readonly property color textSecondary: night ? "#9E9E9E" : "#666666"
    readonly property color textTertiary: night ? "#97949f" : "#6c6975"
    readonly property color textDisabled: night ? "#7a7883" : "#8b8993"

    // --- focus (keyboard only) -----------------------------------------
    readonly property color focusOuter: night ? "#f1f0f4" : "#17151c"
    readonly property color focusInner: night ? "#b2000000" : "#b2ffffff"

    // --- status ----------------------------------------------------------
    readonly property color critical: night ? "#ff6b85" : "#c4264b"
    readonly property color caution: night ? "#ffc857" : "#9a6200"
    readonly property color success: night ? "#5fe0a1" : "#0e7c48"
    readonly property color info: night ? "#8fb8ff" : "#2f5fc9"
    readonly property color shadow: night ? "#000000" : "#17151c"

    // --- brand, the same in both modes ----------------------------------
    readonly property color brandViolet: "#0078D7"
    readonly property color brandMagenta: "#0078D7"

    // --- type (Inter; Yuno's body is 10 pt, Segoe's 14 px optically) ----
    readonly property font caption: Qt.font({ family: "Inter", pointSize: 9, weight: Font.Normal })
    readonly property font captionStrong: Qt.font({ family: "Inter", pointSize: 9, weight: Font.DemiBold })
    readonly property font body: Qt.font({ family: "Inter", pointSize: 10, weight: Font.Normal })
    readonly property font bodyStrong: Qt.font({ family: "Inter", pointSize: 10, weight: Font.DemiBold })
    readonly property font bodyLarge: Qt.font({ family: "Inter", pointSize: 12.75, weight: Font.Normal })
    readonly property font tileTitle: Qt.font({ family: "Inter", pointSize: 11.25, weight: Font.DemiBold })
    readonly property font subtitle: Qt.font({ family: "Inter", pointSize: 14.25, weight: Font.Normal })
    readonly property font title: Qt.font({ family: "Inter Display", pointSize: 20.25, weight: Font.Light })
    readonly property font titleLarge: Qt.font({ family: "Inter Display", pointSize: 28.5, weight: Font.DemiBold })
    readonly property int captionLineHeight: 16
    readonly property int bodyLineHeight: 20
    readonly property int subtitleLineHeight: 26
    readonly property int titleLineHeight: 34

    // --- geometry ------------------------------------------------------
    readonly property int s1: 2
    readonly property int s2: 4
    readonly property int s3: 8
    readonly property int s4: 12
    readonly property int s5: 16
    readonly property int s6: 20
    readonly property int s7: 24
    readonly property int s8: 32

    // --- the look: yunoshellrc [Appearance] Look ------------------------
    // Use square controls by default, retaining ShellLook for previews.
    property string forceLook: "windows10"
    readonly property ShellLook _shellLook: ShellLook {}
    readonly property string look: forceLook === "windows10" || forceLook === "windows11" ? forceLook
                                 : forceLook !== "" ? "windows11" : _shellLook.look
    readonly property bool windows10: look === "windows10"

    readonly property real radiusControl: 0
    readonly property real radiusOverlay: 0
    readonly property real radiusSmall: 0

    readonly property int controlHeight: 32
    readonly property int controlMinWidth: 120     // the right side of a card
    readonly property int iconSize: 20             // card and nav icons
    readonly property int actionIconSize: 13       // chevron, open-elsewhere
    readonly property int cardPadding: 8
    readonly property int cardMinHeight: 68        // a row with a description
    readonly property int cardMinHeightCompact: 64 // a row without one
    readonly property int cardIconLeft: 8
    readonly property int cardTextLeft: 40
    readonly property int cardHeaderGap: 24        // header block to its control
    readonly property int cardActionGap: 14        // control to chevron
    readonly property int cardWrapWidth: 476       // below this the control goes under
    readonly property int cardWrapWidthNoIcon: 286
    readonly property int cardSpacing: 1
    readonly property int expanderRowHeight: 52
    readonly property int sectionHeaderTop: 28
    readonly property int sectionHeaderBottom: 8
    readonly property int toggleWidth: 44
    readonly property int toggleHeight: 20
    readonly property int toggleKnob: 10
    readonly property int toggleKnobHover: 10
    readonly property int sliderWidth: 240
    readonly property int sliderTrack: 4
    readonly property int sliderThumb: 20
    readonly property int progressHeight: 3
    readonly property int pillWidth: 3
    readonly property int pillHeight: 18
    readonly property int contentMaxWidth: 1000
    readonly property int contentPadding: 24
    readonly property int tileMinWidth: 260
    readonly property int tileMinHeight: 96
    readonly property int tileIconSize: 40
    readonly property int dialogMinWidth: 320
    readonly property int dialogMaxWidth: 548
    readonly property int popupItemHeight: 32
    readonly property int focusRingOffset: 3       // outer 2 + inner 1, outside the control

    // --- motion ------------------------------------------------------
    // Plasma's animation speed (kdeglobals AnimationDurationFactor) as
    // Kirigami reads it: 200 ms at speed 1. Writable for the tests.
    property real motionFactor: Kirigami.Units.longDuration / 200
    // "no animations" leaves Kirigami 1 ms: that is off
    readonly property bool animationsOff: motionFactor * 200 <= 1
    readonly property int durationFaster: animationsOff ? 0 : Math.round(83 * motionFactor)
    readonly property int durationFast: animationsOff ? 0 : Math.round(167 * motionFactor)
    readonly property int durationNormal: animationsOff ? 0 : Math.round(250 * motionFactor)
    readonly property int durationSlow: animationsOff ? 0 : Math.round(333 * motionFactor)
    readonly property int durationFlash: animationsOff ? 0 : Math.round(1200 * motionFactor)
    // enter: decelerate, like cubic-bezier(0, 0, 0, 1); exit: accelerate
    readonly property int easingEnter: Easing.OutQuint
    readonly property int easingFast: Easing.OutCubic
    readonly property int easingExit: Easing.InCubic

    // --- helpers ------------------------------------------------------

    // Night or Day and the accent, from a window background, its text
    // and the highlight. Before the platform theme is loaded every role
    // is black; Qt's own palette and Plasma's built-in one are what a
    // program gets with no colour scheme at all. Yuno never ships those,
    // so all three paint Yuno Night with the Yuno accent.
    function readScheme(background, text, highlight) {
        if (contrast(background, text) <= 1.5 || isFallbackPalette(background, highlight))
            return { night: true, accent: Qt.color("#0078D7") }
        // Map the original Yuno violet to Windows blue and respect background polarity.
        if (Qt.colorEqual(highlight, Qt.rgba(123 / 255, 60 / 255, 1, 1)))
            return { night: luminance(background) < 0.5, accent: Qt.color("#0078D7") }
        return { night: luminance(background) < 0.5, accent: Qt.color(highlight) }
    }

    function isFallbackPalette(background, highlight) {
        const windows = ["#efefef", "#eff0f1"]
        const highlights = ["#308cc6", "#3daee9"]
        return windows.some(c => Qt.colorEqual(background, c))
            && highlights.some(c => Qt.colorEqual(highlight, c))
    }

    // WCAG 2 relative luminance
    function luminance(c) {
        c = Qt.color(c)
        function lin(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
    }

    function contrast(a, b) {
        const la = luminance(a), lb = luminance(b)
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
    }

    // a moved toward b by t (0..1), opaque, kept on 8 bits
    function mix(a, b, t) {
        a = Qt.color(a); b = Qt.color(b)
        function ch(x, y) { return Math.round((x + (y - x) * t) * 255) / 255 }
        return Qt.rgba(ch(a.r, b.r), ch(a.g, b.g), ch(a.b, b.b), 1)
    }

    // The shades of any accent: hover and pressed a step lighter or
    // darker, text on it white or Yuno ink (whichever reads), and an
    // accent text colour lightened (Night) or darkened (Day) until it
    // reads on the window. The Qt style derives them the same way.
    function deriveAccent(accent, isNight) {
        accent = Qt.color(accent)
        const base = Qt.color(isNight ? "#141318" : "#f5f4f7")
        const light = Qt.color("#ffffff"), dark = Qt.color("#17151c")
        const onAccent = contrast(light, accent) >= 4.5 ? light
                       : contrast(dark, accent) >= 4.5 ? dark
                       : contrast(light, accent) >= contrast(dark, accent) ? light : dark
        const lighter = Qt.colorEqual(onAccent, dark)
        const toward = isNight ? "#ffffff" : "#000000"
        let text = accent
        let t = 0
        while (contrast(text, base) < 4.5 && t < 1) {
            t = Math.min(1, t + 0.02)
            text = mix(accent, toward, t)
        }
        const disabled = mix(base, accent, 0.35)
        return {
            hover: mix(accent, isNight || lighter ? "#ffffff" : "#000000", 0.12),
            pressed: mix(accent, lighter ? "#ffffff" : "#000000", isNight ? 0.12 : 0.24),
            text: text,
            disabled: disabled,
            onAccent: onAccent
        }
    }

    // A status name ("success", "caution", "critical", "info") as a colour
    function statusColor(status) {
        switch (status) {
        case "success": return success
        case "caution": case "warning": return caution
        case "critical": case "error": return critical
        case "info": case "informational": return info
        }
        return textSecondary
    }
}
