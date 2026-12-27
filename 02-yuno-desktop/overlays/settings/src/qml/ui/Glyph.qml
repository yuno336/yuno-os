// SPDX-License-Identifier: GPL-3.0-or-later
// The small line glyphs of Settings (chevrons, check, close, open
// elsewhere, eye...), drawn here so they follow the text colour and
// stay sharp at any size. Each is designed on a 16 px grid.
import QtQuick
import QtQuick.Shapes

Item {
    id: glyph

    // chevron-right, chevron-left, chevron-down, chevron-up, arrow-left,
    // open-external, check, close, minus, exclamation, info, dot, more,
    // copy, eye, eye-off, search
    property string name: "chevron-right"
    property color color: Theme.text
    property real size: 16
    // stroke width on the 16 px grid
    property real weight: 1.5

    implicitWidth: size
    implicitHeight: size
    Accessible.ignored: true

    readonly property var _paths: ({
        "system": [{ d: "M3 4H13V11H3Z M3 11L1 13H15L13 11" }],
        "devices": [{ d: "M6 9H1V1H14V3 M8 5H15V15H8Z M3 3H4 M6 3H7 M3 6H5 M10 8H13 M11 13H12" }],
        "devices/phone": [{ d: "M4 1H12V15H4Z M7.5 13H8.5" }],
        "network": [{ d: "M1 8A7 7 0 1 0 15 8A7 7 0 1 0 1 8 M1.8 5H14.2 M1.8 11H14.2 M8 1C4 3 4 13 8 15C12 13 12 3 8 1" }],
        "personalization": [{ d: "M8 5H1V13H14V8 M6 15H10 M8 13V15 M6 10L7 7L13 1L15 3L9 9Z" }],
        "apps": [{ d: "M1 1H3V3H1Z M1 7H3V9H1Z M1 13H3V15H1Z M6 2H15 M6 8H15 M6 14H15" }],
        "accounts": [{ d: "M4 5A4 4 0 1 0 12 5A4 4 0 1 0 4 5 M2 15A6 6 0 0 1 14 15" }],
        "time": [{ d: "M10 6A5 5 0 1 0 5 11 M6 3V6H8 M6 15L9 8L12 15 M7 13H11 M11 8H15 M13 6V8 M14 8L12 11L15 13" }],
        "gaming": [{ d: "M1 8A7 7 0 1 0 15 8A7 7 0 1 0 1 8 M3 13Q5 6 12 2 M13 13Q11 6 4 2" }],
        "accessibility": [{ d: "M7 1A7 7 0 1 0 15 9 M6 4A1.5 1.5 0 1 0 9 4A1.5 1.5 0 1 0 6 4 M4 7H12 M8 7V10L5 13 M8 10L11 13" }],
        "privacy/file-search": [{ d: "M6 6A4.5 4.5 0 1 0 15 6A4.5 4.5 0 1 0 6 6 M7 9L1 15" }],
        "privacy": [{ d: "M3 7H13V15H3Z M5 7V4A3 3 0 0 1 11 4V7" }],
        "update": [{ d: "M1 6A7 7 0 0 1 14 5 M11 5H15V1 M15 10A7 7 0 0 1 2 11 M5 11H1V15" }],
        "chevron-right": [{ d: "M6 3 L11 8 L6 13" }],
        "chevron-left": [{ d: "M10 3 L5 8 L10 13" }],
        "chevron-down": [{ d: "M3 6 L8 11 L13 6" }],
        "chevron-up": [{ d: "M3 10 L8 5 L13 10" }],
        "arrow-left": [{ d: "M13.5 8 L2.5 8" }, { d: "M7 3.5 L2.5 8 L7 12.5" }],
        "open-external": [{ d: "M7 2.75 L4.25 2.75 Q2.75 2.75 2.75 4.25 L2.75 11.75 Q2.75 13.25 4.25 13.25 L11.75 13.25 Q13.25 13.25 13.25 11.75 L13.25 9" },
                          { d: "M9.5 2.75 L13.25 2.75 L13.25 6.5" }, { d: "M13 3 L7.5 8.5" }],
        "check": [{ d: "M3.25 8.5 L6.5 11.75 L12.75 4.75" }],
        "close": [{ d: "M4 4 L12 12" }, { d: "M12 4 L4 12" }],
        "minus": [{ d: "M3.5 8 L12.5 8" }],
        "exclamation": [{ d: "M8 3.5 L8 9" }, { d: "M8 12 m-1.1 0 a1.1 1.1 0 1 0 2.2 0 a1.1 1.1 0 1 0 -2.2 0", fill: true }],
        "info": [{ d: "M8 7.25 L8 12.5" }, { d: "M8 4.25 m-1.1 0 a1.1 1.1 0 1 0 2.2 0 a1.1 1.1 0 1 0 -2.2 0", fill: true }],
        "dot": [{ d: "M8 8 m-3 0 a3 3 0 1 0 6 0 a3 3 0 1 0 -6 0", fill: true }],
        "more": [{ d: "M3 8 m-1.25 0 a1.25 1.25 0 1 0 2.5 0 a1.25 1.25 0 1 0 -2.5 0", fill: true },
                 { d: "M8 8 m-1.25 0 a1.25 1.25 0 1 0 2.5 0 a1.25 1.25 0 1 0 -2.5 0", fill: true },
                 { d: "M13 8 m-1.25 0 a1.25 1.25 0 1 0 2.5 0 a1.25 1.25 0 1 0 -2.5 0", fill: true }],
        "copy": [{ d: "M5.75 2.75 L11.75 2.75 Q13.25 2.75 13.25 4.25 L13.25 10.25" },
                 { d: "M3.75 5.25 L9.75 5.25 Q10.75 5.25 10.75 6.25 L10.75 12.25 Q10.75 13.25 9.75 13.25 L3.75 13.25 Q2.75 13.25 2.75 12.25 L2.75 6.25 Q2.75 5.25 3.75 5.25 Z" }],
        "eye": [{ d: "M1.75 8 Q8 0.5 14.25 8 Q8 15.5 1.75 8 Z" },
                { d: "M8 8 m-2.25 0 a2.25 2.25 0 1 0 4.5 0 a2.25 2.25 0 1 0 -4.5 0" }],
        "eye-off": [{ d: "M1.75 8 Q8 0.5 14.25 8 Q8 15.5 1.75 8 Z" },
                    { d: "M8 8 m-2.25 0 a2.25 2.25 0 1 0 4.5 0 a2.25 2.25 0 1 0 -4.5 0" },
                    { d: "M2.5 2.5 L13.5 13.5" }],
        "search": [{ d: "M6.75 6.75 m-4.25 0 a4.25 4.25 0 1 0 8.5 0 a4.25 4.25 0 1 0 -8.5 0" }, { d: "M9.9 9.9 L13.75 13.75" }]
    })

    readonly property var _parts: _paths[name] || []

    Shape {
        id: shape
        width: 16
        height: 16
        scale: glyph.size / 16
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        // no glyph has more than three strokes
        GlyphPath { part: glyph._parts[0] }
        GlyphPath { part: glyph._parts[1] }
        GlyphPath { part: glyph._parts[2] }
    }

    component GlyphPath: ShapePath {
        property var part
        strokeColor: part && !part.fill ? glyph.color : "transparent"
        strokeWidth: part && !part.fill ? glyph.weight : 0
        fillColor: part && part.fill ? glyph.color : "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathSvg { path: part ? part.d : "M0 0" }
    }
}
