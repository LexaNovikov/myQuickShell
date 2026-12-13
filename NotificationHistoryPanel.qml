pragma ComponentBehavior: Bound

import QtQuick
import "theme"

Item {
    id: historyPanel
    property var entries: []
    property color accentColor: "#25d8a3"
    property color cardColor: "#161616"
    property bool doNotDisturb: false
    property bool clearing: false
    property bool expanded: false
    property bool embedded: false
    property var resolveSource: null
    readonly property int previewCardHeight: 84
    readonly property int listTopOffset: embedded ? (expanded ? 32 : 0) : 92
    readonly property int preferredHeight: entries.length === 0 ? (embedded ? 0 : 88)
        : (expanded ? (embedded ? 280 : 388) : listTopOffset + previewCardHeight)
    signal backRequested()
    signal toggleExpandedRequested()
    signal clearRequested()
    signal doNotDisturbToggleRequested()
    signal sourceRequested(var source)

    function clearAnimated() {
        if (clearing || entries.length === 0) return

        let visibleCards = []
        for (let index = 0; index < historyRepeater.count; ++index) {
            const card = historyRepeater.itemAt(index)
            if (!card || card.y + card.height <= notificationList.contentY
                    || card.y >= notificationList.contentY + notificationList.height)
                continue
            visibleCards.push(card)
        }

        if (visibleCards.length === 0) {
            clearRequested()
            return
        }

        for (let index = 0; index < visibleCards.length; ++index)
            visibleCards[index].clearOrder = visibleCards.length - 1 - index

        clearing = true
        clearFinish.interval = (visibleCards.length - 1) * 75 + 300
        clearFinish.restart()
    }

    onExpandedChanged: notificationList.contentY = 0

    Timer {
        id: clearFinish
        onTriggered: {
            historyPanel.clearRequested()
            historyPanel.clearing = false
        }
    }

    Column {
        anchors.fill: parent
        spacing: 8

        Rectangle {
            width: parent.width; height: 52; radius: 26
            visible: !historyPanel.embedded
            color: historyPanel.cardColor

            BackButton {
                anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                color: historyPanel.accentColor
                onClicked: historyPanel.backRequested()
            }

            Text {
                anchors.centerIn: parent
                text: "Уведомления"
                color: "#ffffff"
                font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 18
            }

            Rectangle {
                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                width: 40; height: 40; radius: 20
                color: historyPanel.accentColor
                Canvas {
                    anchors.centerIn: parent
                    width: 22; height: 22
                    property bool silent: historyPanel.doNotDisturb
                    onSilentChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        ctx.clearRect(0, 0, width, height)
                        ctx.strokeStyle = "#050505"
                        ctx.fillStyle = "#050505"
                        ctx.lineWidth = 1.8
                        ctx.lineCap = "round"
                        ctx.lineJoin = "round"
                        ctx.beginPath()
                        ctx.moveTo(5, 16)
                        ctx.quadraticCurveTo(7, 14, 7, 9)
                        ctx.quadraticCurveTo(7, 4, 11, 4)
                        ctx.quadraticCurveTo(15, 4, 15, 9)
                        ctx.quadraticCurveTo(15, 14, 17, 16)
                        ctx.closePath()
                        ctx.stroke()
                        ctx.beginPath()
                        ctx.arc(11, 18, 1.4, 0, Math.PI * 2)
                        ctx.fill()
                        if (silent) {
                            ctx.lineWidth = 2.2
                            ctx.beginPath()
                            ctx.moveTo(3, 19)
                            ctx.lineTo(19, 3)
                            ctx.stroke()
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: historyPanel.doNotDisturbToggleRequested()
                }
            }
        }

        Item {
            width: parent.width
            height: historyPanel.entries.length > 0 ? 24 : 0
            visible: historyPanel.entries.length > 0 && (!historyPanel.embedded || historyPanel.expanded)
            Text {
                anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                text: historyPanel.expanded ? "Свернуть"
                    : (historyPanel.entries.length > 1
                        ? "Показать ещё · " + (historyPanel.entries.length - 1) : "Развернуть")
                color: historyPanel.accentColor
                font.family: ShellTheme.fontFamily; font.pixelSize: 14
                MouseArea {
                    anchors.fill: parent
                    enabled: !historyPanel.clearing
                    cursorShape: Qt.PointingHandCursor
                    onClicked: historyPanel.toggleExpandedRequested()
                }
            }
            Text {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                text: "Очистить"
                color: historyPanel.accentColor
                font.family: ShellTheme.fontFamily; font.pixelSize: 14
                MouseArea {
                    anchors.fill: parent
                    enabled: !historyPanel.clearing
                    cursorShape: Qt.PointingHandCursor
                    onClicked: historyPanel.clearAnimated()
                }
            }
        }

        Flickable {
            id: notificationList
            width: parent.width
            height: Math.max(0, parent.height - historyPanel.listTopOffset)
            visible: historyPanel.entries.length > 0
            interactive: historyPanel.expanded
            contentHeight: historyItems.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: historyItems
                width: parent.width
                spacing: 8

                Repeater {
                    id: historyRepeater
                    model: historyPanel.expanded ? historyPanel.entries : historyPanel.entries.slice(0, 1)
                    delegate: Rectangle {
                        id: notificationCard
                        required property var modelData
                        property int clearOrder: -1
                        readonly property var source: historyPanel.expanded && historyPanel.resolveSource
                            ? historyPanel.resolveSource(modelData) : null
                        readonly property bool clickable: !historyPanel.clearing
                            && (!historyPanel.expanded || source !== null)
                        width: historyItems.width
                        height: historyPanel.expanded ? Math.max(94, 55 + bodyText.implicitHeight + 12)
                            : historyPanel.previewCardHeight
                        radius: 18
                        color: historyPanel.cardColor
                        transform: Translate { id: clearOffset }

                        SequentialAnimation {
                            running: historyPanel.clearing && notificationCard.clearOrder >= 0
                            PauseAnimation { duration: Math.max(0, notificationCard.clearOrder) * 75 }
                            ParallelAnimation {
                                NumberAnimation {
                                    target: clearOffset; property: "x"
                                    from: 0; to: notificationCard.width + 28
                                    duration: 280; easing.type: Easing.InCubic
                                }
                                NumberAnimation {
                                    target: notificationCard; property: "opacity"
                                    from: 1; to: 0
                                    duration: 240; easing.type: Easing.InQuad
                                }
                            }
                        }

                        Text {
                            anchors { left: parent.left; top: parent.top; leftMargin: 14; topMargin: 12 }
                            width: parent.width - 120
                            text: parent.modelData.app
                            textFormat: Text.PlainText
                            color: historyPanel.accentColor
                            elide: Text.ElideRight
                            font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 12
                        }
                        Text {
                            anchors { right: parent.right; top: parent.top; rightMargin: 14; topMargin: 12 }
                            text: parent.modelData.time
                            color: "#999999"
                            font.family: ShellTheme.fontFamily; font.pixelSize: 12
                        }
                        Text {
                            anchors { left: parent.left; right: parent.right; top: parent.top
                                      leftMargin: 14; rightMargin: 14; topMargin: 31 }
                            text: parent.modelData.summary
                            textFormat: Text.PlainText
                            color: "#ffffff"
                            elide: Text.ElideRight
                            font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 16
                        }
                        Text {
                            id: bodyText
                            anchors { left: parent.left; right: parent.right; top: parent.top
                                      leftMargin: 14; rightMargin: 14; topMargin: 55 }
                            text: parent.modelData.body
                            textFormat: Text.PlainText
                            color: "#c8c8c8"
                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                            maximumLineCount: historyPanel.expanded ? 2147483647 : 1
                            elide: historyPanel.expanded ? Text.ElideNone : Text.ElideRight
                            font.family: ShellTheme.fontFamily; font.pixelSize: 14
                        }
                        TapHandler {
                            enabled: notificationCard.clickable
                            onTapped: {
                                if (historyPanel.expanded)
                                    historyPanel.sourceRequested(notificationCard.source)
                                else
                                    historyPanel.toggleExpandedRequested()
                            }
                        }
                        HoverHandler {
                            enabled: notificationCard.clickable
                            cursorShape: Qt.PointingHandCursor
                        }
                    }
                }
            }
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: !historyPanel.embedded && historyPanel.entries.length === 0
            text: "Нет уведомлений"
            color: "#aaaaaa"
            font.family: ShellTheme.fontFamily; font.pixelSize: 14
        }
    }
}
