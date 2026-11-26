import QtQuick

Canvas {
    id: glyph
    property string kind: "mic"
    property bool active: true
    property color ink: "#ffffff"
    width: 22
    height: 22

    onKindChanged: requestPaint()
    onActiveChanged: requestPaint()
    onInkChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        ctx.fillStyle = ink
        ctx.strokeStyle = ink
        ctx.lineWidth = 1.8
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        if (kind === "mic") {
            ctx.fillRect(8.6, 4.7, 4.8, 6.3)
            ctx.beginPath()
            ctx.arc(11, 4.7, 2.4, Math.PI, 0)
            ctx.arc(11, 11, 2.4, 0, Math.PI)
            ctx.fill()
            ctx.beginPath()
            ctx.arc(11, 11.6, 6.2, 0, Math.PI)
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(11, 17.8)
            ctx.lineTo(11, 20)
            ctx.moveTo(7.4, 20)
            ctx.lineTo(14.6, 20)
            ctx.stroke()
        } else if (kind === "speaker") {
            ctx.beginPath()
            ctx.moveTo(2.6, 8)
            ctx.lineTo(6.8, 8)
            ctx.lineTo(11.2, 4.2)
            ctx.lineTo(11.2, 17.8)
            ctx.lineTo(6.8, 14)
            ctx.lineTo(2.6, 14)
            ctx.closePath()
            ctx.fill()
            if (active) {
                ctx.beginPath()
                ctx.arc(10.3, 11, 4.1, -0.8, 0.8)
                ctx.stroke()
                ctx.beginPath()
                ctx.arc(10.3, 11, 7.1, -0.8, 0.8)
                ctx.stroke()
            }
        } else if (kind === "stop") {
            ctx.fillRect(5, 5, 12, 12)
        }

        if (!active && kind !== "stop") {
            ctx.strokeStyle = "#ed414b"
            ctx.lineWidth = 2.3
            ctx.beginPath()
            ctx.moveTo(3, 19)
            ctx.lineTo(19, 3)
            ctx.stroke()
        }
    }
}
