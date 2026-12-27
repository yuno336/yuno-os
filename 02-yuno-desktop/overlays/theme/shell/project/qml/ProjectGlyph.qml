import QtQuick

Canvas {
    id: glyph
    required property string mode
    width: 90
    height: 42
    onModeChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        ctx.lineWidth = 3
        for (let i = 0; i < 2; ++i) {
            ctx.save()
            ctx.strokeStyle = (i ? mode === "pc-only" : mode === "second-only") ? "rgba(255,255,255,0.5)" : "white"
            ctx.translate(i ? 46 : 0, i ? 0 : 10)
            ctx.strokeRect(i ? 1.5 : 7.5, 1.5, i ? 42 : 30, i ? 27 : 18)
            if (!i) {
                ctx.beginPath()
                ctx.moveTo(7.5, 19.5)
                ctx.lineTo(1.5, 26.5)
                ctx.lineTo(1.5, 28.5)
                ctx.lineTo(43.5, 28.5)
                ctx.lineTo(43.5, 26.5)
                ctx.lineTo(37.5, 19.5)
                ctx.stroke()
            }
            if (i ? mode !== "pc-only" : mode !== "second-only") {
                const extend = i && mode === "extend"
                ctx.beginPath()
                ctx.arc(extend ? 1.5 : i ? 42 : 37, i ? 28 : 19, i ? 19 : 12,
                        extend ? -Math.PI / 2 : Math.PI, extend ? 0 : 1.5 * Math.PI)
                ctx.stroke()
            }
            ctx.restore()
        }
    }
}
