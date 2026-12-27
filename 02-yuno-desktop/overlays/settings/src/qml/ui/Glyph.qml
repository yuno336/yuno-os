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
        "accent": [{ d: "M2 14L4 10L12 2L14 4L6 12ZM9 5L11 7M9 14H15" }],
        "transparency": [{ d: "M1 1H10V10H1ZM6 6H15V15H6Z" }],
        "hardware": [{ d: "M3 3H13V13H3ZM6 6H10V10H6ZM6 1V3M10 1V3M6 13V15M10 13V15M1 6H3M1 10H3M13 6H15M13 10H15" }],
        "status-warning": [{ d: "M8 1L15 14H1ZM8 6V9M8 11V12" }],
        "status-ok": [{ d: "M1 8A7 7 0 1 0 15 8A7 7 0 1 0 1 8M4 8L7 11L12 5" }],
        "status-updating": [{ d: "M2 6A6 6 0 0 1 13 5M13 1V5H9M14 10A6 6 0 0 1 3 11M3 15V11H7" }],
        "permissions": [{ d: "M8 1L14 3V8Q14 12 8 15Q2 12 2 8V3ZM5 8L7 10L11 6" }],
        "terminate": [{ d: "M1 1H15V15H1ZM5 5L11 11M11 5L5 11" }],
        "uninstall": [{ d: "M1 4H15M6 4V1H10V4M3 4L4 15H12L13 4M6 7V12M10 7V12" }],
        "windows-programs": [{ d: "M1 2H15V14H1ZM1 5H15M8 5V14" }],
        "autoplay": [{ d: "M1 8A7 7 0 1 0 15 8A7 7 0 1 0 1 8M6 4L12 8L6 12Z" }],
        "privacy-files": [{ d: "M1 3H6L8 5H15V14H1ZM1 7H15" }],
        "game-mode": [{ d: "M4 4H12Q14 4 15 13L11 10H5L1 13Q2 4 4 4ZM4 7H7M5.5 5.5V8.5M10 8H10.5M12 6H12.5" }],
        "update-history": [{ d: "M2 6A6 6 0 1 1 2 10M1 2V6H5M8 5V8L11 10" }],
        "chassis-desktop": [{ d: "M1 4H10V12H1ZM5 12V14M3 14H7M12 2H15V14H12ZM13 5H14" }],
        "chassis-tablet": [{ d: "M3 1H13V15H3ZM7 13H9" }],
        "network-advanced": [{ d: "M1 4H5M8 4H15M1 12H9M12 12H15M5 2H8V6H5ZM9 10H12V14H9Z" }],
        "installed-apps": [{ d: "M.5 2.5H9.5V6.5H.5ZM11.5 2.5H15.5V6.5H11.5ZM.5 9.5H4.5V13.5H.5ZM6.5 9.5H15.5V13.5H6.5Z" }],
        "default-apps": [{ d: "M1 2H15V14H1ZM4 8L7 11L12 5" }],
        "accessibility-audio": [{ d: "M1 6H4L7 3V13L4 10H1ZM10 5Q13 8 10 11M12 2Q18 8 12 14" }],
        "accessibility-keyboard": [{ d: "M1 4H15V13H1ZM3 7H4M6 7H7M9 7H10M12 7H13M4 10H12" }],
        "accessibility-mouse": [{ d: "M3 6A5 5 0 0 1 13 6V10A5 5 0 0 1 3 10ZM8 1V6" }],
        "status-info": [{ d: "M1 8A7 7 0 1 0 15 8A7 7 0 1 0 1 8M8 7V12M8 4V5" }],
        "status-restart": [{ d: "M2 7A6 6 0 1 1 3 12M1 3V8H6M8 5V8L11 10" }],
        "yuno-update": [{ d: "M2 6A6 6 0 0 1 13 5M13 1V5H9M14 10A6 6 0 0 1 3 11M3 15V11H7" }],
        "reset": [{ d: "M2 7A6 6 0 1 1 3 12M1 3V8H6M8 5V8L11 10" }],
        "phone": [{ d: "M4 1H12V15H4Z M7.5 13H8.5" }],
        "privacy-camera": [{ d: "M1 5H5L6 3H10L11 5H15V14H1ZM5 9A3 3 0 1 0 11 9A3 3 0 1 0 5 9" }],
        "pen": [{ d: "M2 14L4 10L12 2L14 4L6 12ZM9 5L11 7M9 14H15" }],
        "device-security": [{ d: "M8 1L14 3V8Q14 12 8 15Q2 12 2 8V3ZM5 8L7 10L11 6" }],
        "firmware": [{ d: "M3 3H13V13H3ZM6 6H10V10H6ZM6 1V3M10 1V3M6 13V15M10 13V15M1 6H3M1 10H3M13 6H15M13 10H15" }],
        "other-users": [{ d: "M4 5A4 4 0 1 0 12 5A4 4 0 1 0 4 5 M2 15A6 6 0 0 1 14 15" }],
        "chassis-laptop": [{ d: "M3 4H13V11H3Z M3 11L1 13H15L13 11" }],
        "chassis-all-in-one": [{ d: "M.5 2.5H14.5V11.5H.5ZM7.5 12V14M5 14.5H10" }],
        "home": [{ d: "M1 8L8 1L15 8M3 6V14H6V9H10V14H13V6" }],
        "display": [{ d: "M.5 2.5H14.5V11.5H.5ZM7.5 12V14M5 14.5H10" }],
        "night-light": [{ d: "M7 1A7 7 0 1 1 1 13A8 8 0 0 0 7 1Z" }],
        "focus": [{ d: "M7 1A7 7 0 1 1 1 13A8 8 0 0 0 7 1Z" }],
        "graphics": [{ d: "M1 14H15M2 11L6 6L9 9L15 2" }],
        "performance": [{ d: "M1 14H15M2 11L6 6L9 9L15 2" }],
        "sound": [{ d: "M1 6H4L7 3V13L4 10H1ZM10 5Q13 8 10 11M12 2Q18 8 12 14" }],
        "audio": [{ d: "M1 6H4L7 3V13L4 10H1ZM10 5Q13 8 10 11M12 2Q18 8 12 14" }],
        "volume-mixer": [{ d: "M1 4H5M8 4H15M1 12H9M12 12H15M5 2H8V6H5ZM9 10H12V14H9Z" }],
        "advanced": [{ d: "M1 4H5M8 4H15M1 12H9M12 12H15M5 2H8V6H5ZM9 10H12V14H9Z" }],
        "sound-devices": [{ d: "M1 11V8A7 7 0 0 1 15 8V11M1 9H4V14H1ZM12 9H15V14H12Z" }],
        "notifications": [{ d: "M.5 2.5H15.5V12.5H11L8 15.5L5 12.5H.5Z" }],
        "power": [{ d: "M8 1V8M5 3A6.5 6.5 0 1 0 11 3" }],
        "storage": [{ d: "M.5 5.5H15.5V10.5H.5ZM10 8H11M13 8H14" }],
        "multitasking": [{ d: "M1 1V15M15 1V15M1 4H15M1 12H15M4 6H12V10H4Z" }],
        "clipboard": [{ d: "M5 3H2V14H6M6 2H10V5H6ZM10 3H12V6M7 7H14V15H7Z" }],
        "remote-desktop": [{ d: "M2 4L7 9L2 14M14 2L9 7L14 12" }],
        "recovery": [{ d: "M2 7A6 6 0 1 1 3 12M1 3V8H6M8 5V8L11 10" }],
        "about": [{ d: "M1 8A7 7 0 1 0 15 8A7 7 0 1 0 1 8M8 7V12M8 4V5" }],
        "bluetooth": [{ d: "M3 4L12 12L8 15V1L12 4L3 12" }],
        "printers": [{ d: "M4 6V1H12V6M4 12H1V6H15V12H12M4 10H12V15H4ZM12 8H13" }],
        "cameras": [{ d: "M1 5H5L6 3H10L11 5H15V14H1ZM5 9A3 3 0 1 0 11 9A3 3 0 1 0 5 9" }],
        "mouse": [{ d: "M3 6A5 5 0 0 1 13 6V10A5 5 0 0 1 3 10ZM8 1V6" }],
        "touchpad": [{ d: "M1 3H15V13H1ZM1 10H15M8 10V13" }],
        "status": [{ d: "M1 8A7 7 0 1 0 15 8A7 7 0 1 0 1 8M1 8H15M8 1Q1 8 8 15Q15 8 8 1" }],
        "proxy": [{ d: "M1 8A7 7 0 1 0 15 8A7 7 0 1 0 1 8M1 8H15M8 1Q1 8 8 15Q15 8 8 1" }],
        "wifi": [{ d: "M1 5Q8 -1 15 5M3 8Q8 3 13 8M5 11Q8 8 11 11M8 13V14" }],
        "known-networks": [{ d: "M1 5Q8 -1 15 5M3 8Q8 3 13 8M5 11Q8 8 11 11M8 13V14" }],
        "ethernet": [{ d: "M2 3H14V11H10V14H6V11H2ZM5 3V6M8 3V6M11 3V6" }],
        "vpn": [{ d: "M3 7H13V15H3ZM5 7V4A3 3 0 0 1 11 4V7M8 10V12" }],
        "lock-screen": [{ d: "M3 7H13V15H3ZM5 7V4A3 3 0 0 1 11 4V7M8 10V12" }],
        "hotspot": [{ d: "M6 8A2 2 0 1 0 10 8A2 2 0 1 0 6 8M4 2Q-2 8 4 14M12 2Q18 8 12 14" }],
        "airplane-mode": [{ d: "M7 6V2Q8 0 9 2V6L15 10L9 9V13L11 15L8 14L5 15L7 13V9L1 10Z" }],
        "background": [{ d: "M.5 2.5H15.5V13.5H.5ZM1 10L5 6L12 13M9 10L12 7L15 10M11 5H12" }],
        "colors": [{ d: "M8 15A7 7 0 1 1 15 8Q15 11 11 10Q7 9 9 13Q10 15 8 15ZM4 7H5M7 4H8M11 6H12" }],
        "color-filters": [{ d: "M8 15A7 7 0 1 1 15 8Q15 11 11 10Q7 9 9 13Q10 15 8 15ZM4 7H5M7 4H8M11 6H12" }],
        "themes": [{ d: "M8 5H1V13H14V8M6 15H10M8 13V15M6 10L7 7L13 1L15 3L9 9Z" }],
        "desktop": [{ d: "M1 2H15V14H1ZM1 5H15M5 5V14" }],
        "text-input": [{ d: "M1 4H15V13H1ZM3 7H4M6 7H7M9 7H10M12 7H13M4 10H12" }],
        "keyboard": [{ d: "M1 4H15V13H1ZM3 7H4M6 7H7M9 7H10M12 7H13M4 10H12" }],
        "typing": [{ d: "M1 4H15V13H1ZM3 7H4M6 7H7M9 7H10M12 7H13M4 10H12" }],
        "start": [{ d: "M.5 2.5H9.5V6.5H.5ZM11.5 2.5H15.5V6.5H11.5ZM.5 9.5H4.5V13.5H.5ZM6.5 9.5H15.5V13.5H6.5Z" }],
        "installed": [{ d: "M.5 2.5H9.5V6.5H.5ZM11.5 2.5H15.5V6.5H11.5ZM.5 9.5H4.5V13.5H.5ZM6.5 9.5H15.5V13.5H6.5Z" }],
        "start-folders": [{ d: "M1 3H6L8 5H15V14H1ZM1 7H15" }],
        "taskbar": [{ d: "M.5 4.5H15.5V11.5H.5ZM1 9.5H15" }],
        "fonts": [{ d: "M1 10L4 2L7 10M2 7H6M7 14L11 5L15 14M9 11H13" }],
        "text-size": [{ d: "M1 10L4 2L7 10M2 7H6M7 14L11 5L15 14M9 11H13" }],
        "sounds": [{ d: "M6 12V3L14 1V10M6 12A2.5 2 0 1 1 1 12A2.5 2 0 1 1 6 12M14 10A2.5 2 0 1 1 9 10A2.5 2 0 1 1 14 10" }],
        "default": [{ d: "M1 2H15V14H1ZM4 8L7 11L12 5" }],
        "startup": [{ d: "M4 1L14 8L4 15Z" }],
        "features": [{ d: "M1 2H15V14H1ZM4 8H12M8 4V12" }],
        "date-time": [{ d: "M1 8A7 7 0 1 0 15 8A7 7 0 1 0 1 8M8 3V8L12 10" }],
        "language": [{ d: "M1 4H10M5 1V4M8 4Q7 10 1 12M3 6L8 11M8 15L12 6L15 15M10 12H14" }],
        "visual-effects": [{ d: "M1 8Q8 -2 15 8Q8 18 1 8ZM6 8A2 2 0 1 0 10 8A2 2 0 1 0 6 8" }],
        "mouse-pointer": [{ d: "M2 1L14 8L9 9L12 14L9 15L6 10L3 14Z" }],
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
