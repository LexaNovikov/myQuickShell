import QtQuick

Rectangle {
    id: button
    signal clicked()
    width: 40
    height: 40
    radius: 20

    Accessible.role: Accessible.Button
    Accessible.name: "Назад"
    Accessible.onPressAction: clicked()

    Canvas {
        anchors.centerIn: parent
        width: 22
        height: 22

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.strokeStyle = "#050505"
            ctx.lineWidth = 2.4
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.beginPath()
            ctx.moveTo(9, 5)
            ctx.lineTo(3, 11)
            ctx.lineTo(9, 17)
            ctx.moveTo(3, 11)
            ctx.lineTo(18, 11)
            ctx.stroke()
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
