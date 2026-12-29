// The circular canvas also works with software rendering.
import QtQuick

Item {
    id: root

    property url source: ""
    property int size: 192
    property bool ring: size >= 96
    property bool glow: false // Kept for callers that set glow.

    readonly property url shown: (source.toString() === "" || probe.status === Image.Error)
                                 ? YunoPalette.defaultFace : source
    readonly property real dpr: Screen.devicePixelRatio

    implicitWidth: size
    implicitHeight: size

    Accessible.role: Accessible.Graphic
    Accessible.ignored: true

    // only to learn whether the picture loads
    Image {
        id: probe
        visible: false
        source: root.source
        sourceSize: Qt.size(root.size * root.dpr, root.size * root.dpr)
        asynchronous: true
    }

    Canvas {
        id: disc
        anchors.fill: parent
        antialiasing: true

        property string loaded: ""

        function load() {
            var url = root.shown.toString()
            if (url === "")
                return
            if (isImageLoaded(url))
                requestPaint()
            else
                loadImage(url)
        }

        Component.onCompleted: load()
        onImageLoaded: requestPaint()
        onWidthChanged: requestPaint()
        Connections {
            target: root
            function onShownChanged() { disc.load() }
        }

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var r = width / 2
            var url = root.shown.toString()
            var image = isImageLoaded(url) ? ctx.createImageData(url) : null
            ctx.beginPath()
            ctx.arc(r, r, r, 0, Math.PI * 2)
            if (!image || image.width <= 0 || image.height <= 0) {
                ctx.fillStyle = "#1E1E1E"
                ctx.fill()
                return
            }
            // cover the circle, centred, like PreserveAspectCrop
            var iw = image.width
            var ih = image.height
            var s = Math.max(width / iw, height / ih)
            var dx = (width - iw * s) / 2
            var dy = (height - ih * s) / 2
            ctx.save()
            ctx.translate(dx, dy)
            ctx.scale(s, s)
            ctx.fillStyle = ctx.createPattern(url, "no-repeat")
            ctx.beginPath()
            ctx.arc((r - dx) / s, (r - dy) / s, r / s, 0, Math.PI * 2)
            ctx.fill()
            ctx.restore()
        }
    }

    Rectangle {
        visible: root.ring
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: YunoPalette.highContrast ? "#FFFFFF" : "#66FFFFFF"
    }
}
