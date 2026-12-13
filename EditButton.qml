import QtQuick
import QtQuick.Controls

Button {
    id: editButton
    required property color hoverColor
    width: 20; height: 20
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    background: Rectangle {
        radius: width / 2
        color: editButton.hovered ? editButton.hoverColor : "transparent"
    }
    contentItem: Canvas {
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.translate((width - 14) / 2, (height - 14) / 2)
            ctx.strokeStyle = "#aaaaaa"
            ctx.lineWidth = 1.3
            ctx.lineJoin = "round"
            ctx.beginPath()
            ctx.moveTo(2, 12)
            ctx.lineTo(3, 8)
            ctx.lineTo(9.5, 1.5)
            ctx.lineTo(12.5, 4.5)
            ctx.lineTo(6, 11)
            ctx.closePath()
            ctx.moveTo(8, 3)
            ctx.lineTo(11, 6)
            ctx.stroke()
        }
    }
    padding: 0
}
