pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import "theme"

FocusScope {
    id: editor

    required property string dateKey
    required property color accentColor
    readonly property bool endsNextDay: startField.acceptableInput && endField.acceptableInput
        && endField.text < startField.text
    readonly property bool canSubmit: titleField.text.trim() !== ""
        && startField.acceptableInput && endField.acceptableInput && startField.text !== endField.text
    signal submitted(string title, date start, date end)
    signal canceled()

    function focusTitle() {
        titleField.forceActiveFocus()
    }

    function submit() {
        if (!canSubmit) return

        const [year, month, day] = dateKey.split("-").map(Number)
        const [startHour, startMinute] = startField.text.split(":").map(Number)
        const [endHour, endMinute] = endField.text.split(":").map(Number)
        const start = new Date(year, month - 1, day, startHour, startMinute)
        const end = new Date(year, month - 1, day + (endsNextDay ? 1 : 0), endHour, endMinute)
        if (end > start) submitted(titleField.text.trim(), start, end)
    }

    Keys.onEscapePressed: canceled()

    component EventField: TextField {
        id: field
        height: 34
        color: "#ffffff"
        placeholderTextColor: "#a0a0a0"
        font.family: ShellTheme.fontFamily; font.pixelSize: 14
        leftPadding: 10; rightPadding: 10
        selectByMouse: true

        background: Rectangle {
            radius: 11
            color: "#303030"
            border.width: field.activeFocus ? 1 : 0
            border.color: editor.accentColor
        }
    }

    component EventButton: Button {
        id: button
        height: 30
        font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 13

        contentItem: Text {
            text: button.text
            font: button.font
            color: button.enabled ? "#ffffff" : "#888888"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        background: Rectangle {
            radius: height / 2
            color: button.down ? "#404040" : "#303030"
        }

        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }

    Column {
        anchors { top: parent.top; left: parent.left; right: parent.right }
        spacing: 10

        EventField {
            id: titleField
            width: parent.width
            placeholderText: "Task name"
            Accessible.name: placeholderText
            onAccepted: editor.submit()
        }

        Row {
            id: timeFields
            width: parent.width
            spacing: 8

            Column {
                width: (timeFields.width - timeFields.spacing) / 2
                spacing: 4
                Text {
                    text: "From"; color: "#b0b0b0"
                    font.family: ShellTheme.fontFamily; font.pixelSize: 13
                }
                EventField {
                    id: startField
                    width: parent.width
                    text: "09:00"
                    Accessible.name: "Start time"
                    validator: RegularExpressionValidator { regularExpression: /^([01][0-9]|2[0-3]):[0-5][0-9]$/ }
                    onAccepted: editor.submit()
                }
            }

            Column {
                width: (timeFields.width - timeFields.spacing) / 2
                spacing: 4
                Text {
                    text: "To"; color: "#b0b0b0"
                    font.family: ShellTheme.fontFamily; font.pixelSize: 13
                }
                EventField {
                    id: endField
                    width: parent.width
                    text: "10:00"
                    Accessible.name: "End time"
                    validator: RegularExpressionValidator { regularExpression: /^([01][0-9]|2[0-3]):[0-5][0-9]$/ }
                    onAccepted: editor.submit()
                }
            }
        }

        Text {
            visible: editor.endsNextDay
            text: "Ends next day"
            color: "#b0b0b0"; font.family: ShellTheme.fontFamily; font.pixelSize: 13
        }
    }

    Column {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        spacing: 6

        EventButton {
            width: parent.width
            text: "Open in Google Calendar"
            enabled: editor.canSubmit
            onClicked: editor.submit()
        }

        EventButton {
            width: parent.width
            text: "Cancel"
            onClicked: editor.canceled()
        }
    }
}
