import QtQuick
import Quickshell
import Quickshell.Widgets
import "theme"

Item {
    id: notificationPopup
    property var hostIsland: null
    property var themeRoot: null
    property alias contentColumn: notificationContentColumn
    property alias replyInput: notificationReplyInput
    anchors.fill: parent
    opacity: hostIsland.notificationVisible && !hostIsland.expanded ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 180 } }

    MouseArea {
        cursorShape: Qt.PointingHandCursor
        anchors.fill: parent
        enabled: !hostIsland.notificationReplyOpen
            && (hostIsland.notificationDefaultAction !== null || hostIsland.activeNotificationSource !== null)
        onClicked: hostIsland.openActiveNotification()
    }

    ClippingRectangle {
        anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 11 }
        anchors.verticalCenterOffset: hostIsland.notificationHasButtons ? -19 : 0
        width: 56; height: 56; radius: 28
        color: "#dedede"

        Text {
            anchors.centerIn: parent
            text: hostIsland.activeNotification && hostIsland.activeNotification.appName !== ""
                ? hostIsland.activeNotification.appName.charAt(0).toUpperCase()
                : "•"
            color: "#303030"
            font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 22
            visible: notificationImage.status !== Image.Ready
        }

        Image {
            id: notificationImage
            anchors.fill: parent
            source: hostIsland.notificationImageSource(hostIsland.activeNotification)
            sourceSize.width: 112
            sourceSize.height: 112
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
        }
    }

    Column {
        id: notificationContentColumn
        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
            leftMargin: 79
        }
        width: 260
        spacing: 2
        anchors.verticalCenterOffset: hostIsland.notificationHasButtons ? -19 : 0

        Text {
            width: parent.width
            text: hostIsland.activeNotification
                ? hostIsland.truncatedNotificationText(hostIsland.activeNotification.appName, 24)
                : ""
            color: "#777777"
            font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 12
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
        Text {
            width: parent.width
            text: hostIsland.activeNotification
                ? hostIsland.normalizedNotificationText(hostIsland.activeNotification.summary)
                : ""
            color: "#ffffff"
            font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 16
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
        Text {
            width: parent.width
            text: hostIsland.activeNotification
                ? hostIsland.normalizedNotificationText(hostIsland.activeNotification.body)
                : ""
            color: "#aaaaaa"
            font.family: ShellTheme.fontFamily; font.pixelSize: 14
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            maximumLineCount: 3
            elide: Text.ElideRight
            textFormat: Text.PlainText
            visible: text !== ""
        }
    }

    Rectangle {
        anchors { top: parent.top; right: parent.right; topMargin: 8; rightMargin: 8 }
        width: 24
        height: 24
        radius: 12
        color: notificationCloseMouse.containsMouse ? "#242424" : "#161616"
        z: 10

        Behavior on color { ColorAnimation { duration: 120 } }

        Canvas {
            anchors.centerIn: parent
            width: 10
            height: 10
            onPaint: {
                let ctx = getContext("2d")
                ctx.reset()
                ctx.strokeStyle = "#8d8d8d"
                ctx.lineWidth = 1.6
                ctx.lineCap = "round"
                ctx.beginPath()
                ctx.moveTo(1, 1)
                ctx.lineTo(9, 9)
                ctx.moveTo(9, 1)
                ctx.lineTo(1, 9)
                ctx.stroke()
            }
        }

        MouseArea {
            cursorShape: Qt.PointingHandCursor
            id: notificationCloseMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: hostIsland.dismissActiveNotification()
        }
    }

    Row {
        id: notificationActionRow
        readonly property int buttonCount: hostIsland.notificationButtons.length + (hostIsland.notificationCanReply ? 1 : 0)
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 10; rightMargin: 10; bottomMargin: 10 }
        height: 28
        spacing: 6
        visible: hostIsland.notificationHasButtons && !hostIsland.notificationReplyOpen

        Repeater {
            model: hostIsland.notificationButtons

            Rectangle {
                required property var modelData
                width: (notificationActionRow.width
                        - notificationActionRow.spacing * Math.max(0, notificationActionRow.buttonCount - 1))
                       / Math.max(1, notificationActionRow.buttonCount)
                height: notificationActionRow.height
                radius: 14
                color: "#161616"

                Text {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: hostIsland.normalizedNotificationText(parent.modelData.text) === "Пометить как прочитанное"
                        ? "Mark as read"
                        : hostIsland.truncatedNotificationText(parent.modelData.text, 26)
                    color: "#d0d0d0"
                    font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 14
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    onClicked: hostIsland.invokeNotificationAction(parent.modelData)
                }
            }
        }

        Rectangle {
            width: (notificationActionRow.width
                    - notificationActionRow.spacing * Math.max(0, notificationActionRow.buttonCount - 1))
                   / Math.max(1, notificationActionRow.buttonCount)
            height: notificationActionRow.height
            radius: 14
            color: themeRoot.accentColor
            visible: hostIsland.notificationCanReply

            Text {
                anchors.centerIn: parent
                text: "Reply"
                color: "#050505"
                font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 14
            }
            MouseArea {
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                onClicked: hostIsland.openNotificationReply()
            }
        }
    }

    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 10; rightMargin: 10; bottomMargin: 10 }
        height: 28
        radius: 14
        color: "#161616"
        visible: hostIsland.notificationReplyOpen

        TextInput {
            id: notificationReplyInput
            anchors { left: parent.left; right: replySend.left; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 10 }
            color: "#ffffff"
            font.family: ShellTheme.fontFamily; font.pixelSize: 15
            clip: true
            selectByMouse: true
            enabled: hostIsland.notificationReplyOpen
            focus: hostIsland.notificationReplyOpen

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    hostIsland.sendNotificationReply()
                    event.accepted = true
                } else if (event.key === Qt.Key_Escape) {
                    hostIsland.cancelNotificationReply()
                    event.accepted = true
                }
            }

            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                text: hostIsland.activeNotification
                    ? (hostIsland.activeNotification.inlineReplyPlaceholder || "Ответить")
                    : "Ответить"
                color: "#666666"
                font: notificationReplyInput.font
                visible: notificationReplyInput.text === ""
                elide: Text.ElideRight
            }
        }

        Rectangle {
            id: replySend
            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 3 }
            width: 64; height: 22; radius: 11
            color: notificationReplyInput.text.trim() === "" ? "#262626" : themeRoot.accentColor
            Behavior on color { ColorAnimation { duration: 140 } }

            Text {
                anchors.centerIn: parent
                text: "Send"
                color: notificationReplyInput.text.trim() === "" ? "#777777" : "#050505"
                font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 11
            }
            MouseArea {
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                enabled: notificationReplyInput.text.trim() !== ""
                onClicked: hostIsland.sendNotificationReply()
            }
        }
    }
}
