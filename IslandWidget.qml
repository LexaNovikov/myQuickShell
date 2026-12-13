import QtQuick
import QtQuick.Effects
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Notifications
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Quickshell.Wayland
import "theme"

Rectangle {
    id: island
    property var themeRoot: null
    property var hostWindow: null
    property var settingsPanel: null
    property var mediaWidget: null
    property var systemData: null
    property bool menuOpen: false
    onMenuOpenChanged: {
        if (menuOpen) {
            hideSystemOsd()
            expireActiveNotification()
        }
    }
    readonly property bool recordingPanelVisible: hostWindow && hostWindow.recordingPanelVisible
    anchors.top: parent.top
    anchors.topMargin: recordingPanelVisible ? 6 : 10
    anchors.horizontalCenter: parent.horizontalCenter
    property bool expanded: false
    property bool calendarEditorOpen: false
    property date now: new Date()
    readonly property var calendarEvents: systemData.calendarEvents
    readonly property bool calendarConfigured: systemData.calendarConfigured
    readonly property string calendarError: systemData.calendarError
    property var activeNotification: null
    property bool notificationReplyOpen: false
    property bool calendarHoverArmed: true
    property bool systemOsdVisible: false
    property string systemOsdKind: "volume"
    property string systemOsdTitle: "Volume"
    property int systemOsdValue: 0
    property bool systemOsdMuted: false
    property string systemOsdDetail: ""
    readonly property var osdSinkAudio: Pipewire.defaultAudioSink
        ? Pipewire.defaultAudioSink.audio : null
    readonly property var osdSourceAudio: Pipewire.defaultAudioSource
        ? Pipewire.defaultAudioSource.audio : null
    property bool osdSinkInitialized: false
    property int osdLastSinkVolume: -1
    property bool osdLastSinkMuted: false
    property bool osdSourceInitialized: false
    property int osdLastSourceVolume: -1
    property bool osdLastSourceMuted: false
    property bool osdBrightnessInitialized: false
    property int osdLastBrightness: -1
    property bool osdLayoutInitialized: false
    property int osdLastLayoutIndex: -1
    property var osdLayoutNames: []
    readonly property bool notificationVisible: activeNotification !== null
    readonly property bool notificationCanReply: notificationVisible && activeNotification.hasInlineReply
    readonly property var notificationDefaultAction: {
        if (!activeNotification) return null
        let actions = activeNotification.actions
        for (let index = 0; index < actions.length; ++index) {
            if (actions[index].identifier === "default") return actions[index]
        }
        return null
    }
    readonly property var activeNotificationSource: activeNotification && !notificationDefaultAction
        ? themeRoot.notificationSource(activeNotification.desktopEntry, activeNotification.appName) : null
    readonly property var notificationButtons: {
        let buttons = []
        if (!activeNotification) return buttons
        let actions = activeNotification.actions
        let limit = notificationCanReply ? 1 : 2
        for (let index = 0; index < actions.length && buttons.length < limit; ++index) {
            if (actions[index].identifier !== "default" && actions[index].text !== "")
                buttons.push(actions[index])
        }
        return buttons
    }
    readonly property bool notificationHasButtons: notificationButtons.length > 0 || notificationCanReply
    readonly property int calendarHeight: 335
    readonly property int calendarHistoryGap: 10
    readonly property int calendarHistoryHeight: {
        const available = hostWindow && hostWindow.screen
            ? Math.max(0, hostWindow.screen.height - calendarHeight - calendarHistoryGap - 20)
            : calendarHistory.preferredHeight
        return Math.min(calendarHistory.preferredHeight, available)
    }
    onExpandedChanged: {
        if (!expanded) {
            calendarHistory.expanded = false
            calendarEditorOpen = false
        }
    }
    onCalendarConfiguredChanged: if (!calendarConfigured) calendarEditorOpen = false
    readonly property real targetHeight: recordingPanelVisible ? 54 : (expanded
        ? calendarHeight + (calendarHistoryHeight > 0 ? calendarHistoryGap + calendarHistoryHeight : 0)
        : (notificationVisible
           ? Math.ceil(Math.max(56, notificationPopup.contentColumn.implicitHeight)
                       + 20
                       + ((notificationHasButtons || notificationReplyOpen) ? 38 : 0))
           : (systemOsdVisible ? 58 : 32)))
    readonly property var weekdayNames: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    readonly property string todayKey: dateKey(now.getFullYear(), now.getMonth() + 1, now.getDate())
    property string selectedDateKey: todayKey
    property date displayedMonth: new Date(now.getFullYear(), now.getMonth(), 1)
    property int pendingMonthSteps: 0
    property int monthTransitionDirection: 1
    readonly property var eventDates: {
        let dates = ({})
        for (let index = 0; index < calendarEvents.length; ++index)
            dates[calendarEvents[index].date] = true
        return dates
    }
    readonly property var calendarTasks: {
        let tasks = []
        for (let index = 0; index < calendarEvents.length; ++index) {
            if (calendarEvents[index].date === selectedDateKey)
                tasks.push(calendarEvents[index])
        }
        return tasks.slice(0, 5)
    }
    readonly property var calendarDays: {
        let year = displayedMonth.getFullYear()
        let month = displayedMonth.getMonth()
        let firstWeekday = (new Date(year, month, 1).getDay() + 6) % 7
        let days = []

        for (let index = 0; index < 42; ++index) {
            let date = new Date(year, month, index - firstWeekday + 1)
            let key = dateKey(date.getFullYear(), date.getMonth() + 1, date.getDate())
            days.push({
                number: date.getDate(),
                key: key,
                inCurrentMonth: date.getMonth() === month,
                isToday: date.getFullYear() === now.getFullYear()
                         && date.getMonth() === now.getMonth()
                         && date.getDate() === now.getDate(),
                hasEvents: eventDates[key] === true
            })
        }
        return days
    }

    function dateKey(year, month, day) {
        return year.toString().padStart(4, "0") + "-"
               + month.toString().padStart(2, "0") + "-"
               + day.toString().padStart(2, "0")
    }

    function dateTitle() {
        let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        let day = now.getDate().toString().padStart(2, "0")
        let month = (now.getMonth() + 1).toString().padStart(2, "0")
        return weekdays[now.getDay()] + " " + day + "." + month + "." + now.getFullYear()
    }

    function changeCalendarMonth(offset) {
        pendingMonthSteps += offset
        if (!monthTransition.running) startNextMonthTransition()
    }

    function startNextMonthTransition() {
        if (pendingMonthSteps === 0) return
        monthTransitionDirection = pendingMonthSteps > 0 ? 1 : -1
        pendingMonthSteps -= monthTransitionDirection
        monthTransition.start()
    }

    function refreshCalendar() {
        systemData.refreshCalendar()
    }

    function openNewCalendarEvent(title, start, end) {
        if (!calendarConfigured) return

        const timestamp = date => date.toISOString().replace(/[-:]|\.\d{3}/g, "")
        const url = "https://calendar.google.com/calendar/render?action=TEMPLATE&dates="
            + timestamp(start) + "/" + timestamp(end) + "&text=" + encodeURIComponent(title)
        if (Qt.openUrlExternally(url)) closeCalendarEditor()
    }

    function closeCalendarEditor() {
        calendarEditorOpen = false
        if (!calendarHoverHandler.hovered) calendarCloseDelay.restart()
    }

    function presentNotification(notification) {
        if (menuOpen) {
            notification.tracked = true
            notification.expire()
            return
        }
        if (notificationReplyOpen) {
            console.info("Notification ignored while composing reply:", notification.appName)
            return
        }

        hideSystemOsd()
        const previous = activeNotification
        activeNotification = null
        if (previous) previous.expire()

        notification.tracked = true
        activeNotification = notification
        notificationReplyOpen = false
        notificationFocusDelay.stop()
        notificationPopup.replyInput.text = ""
        notificationTimeout.restart()
    }

    function notificationImageSource(notification) {
        if (!notification) return ""
        let source = notification.image || notification.appIcon || ""
        if (source === "") return ""
        if (source.indexOf("/") !== -1 || source.indexOf(":") !== -1)
            return source
        return Quickshell.iconPath(source)
    }

    function truncatedNotificationText(value, limit) {
        let normalized = (value || "").replace(/\s+/g, " ").trim()
        if (normalized.length <= limit) return normalized
        return normalized.substring(0, Math.max(0, limit - 3)).trim() + "..."
    }

    function normalizedNotificationText(value) {
        return (value || "").replace(/\s+/g, " ").trim()
    }

    function revealSystemOsd(kind, title, value, muted) {
        if (notificationVisible || notificationReplyOpen || menuOpen) return
        systemOsdKind = kind
        systemOsdTitle = title
        systemOsdValue = Math.max(0, Math.min(100, Math.round(value)))
        systemOsdMuted = muted
        systemOsdDetail = ""
        systemOsdVisible = true
        systemOsdHideTimer.restart()
    }

    function updateBatteryWarning(present, percent, status) {
        if (!present || status !== "discharging" || isNaN(percent)) {
            settingsPanel.lastDischargingBatteryPercent = -1
            return
        }
        let previous = settingsPanel.lastDischargingBatteryPercent
        settingsPanel.lastDischargingBatteryPercent = percent
        if (previous < 0 || percent >= previous) return
        if (previous > 5 && percent <= 5)
            revealSystemOsd("battery", "Critical battery", percent, false)
        else if (previous > 20 && percent <= 20)
            revealSystemOsd("battery", "Low battery", percent, false)
    }

    function revealKeyboardLayout(layoutName) {
        if (notificationVisible || notificationReplyOpen || menuOpen) return
        let normalized = (layoutName || "Unknown").trim()
        systemOsdKind = "language"
        systemOsdTitle = "Language"
        systemOsdDetail = normalized
        systemOsdMuted = false
        systemOsdVisible = true
        systemOsdHideTimer.restart()
        console.info("Keyboard layout OSD:", normalized)
    }

    function revealLockKey(key, enabled) {
        revealSystemOsd("keylock", key === "capslock" ? "Caps Lock" : "Num Lock", 0, !enabled)
    }

    function hideSystemOsd() {
        systemOsdHideTimer.stop()
        systemOsdVisible = false
    }

    function updateOsdSink() {
        if (!osdSinkAudio) {
            osdSinkInitialized = false
            return
        }
        let volume = Math.round(osdSinkAudio.volume * 100)
        let muted = osdSinkAudio.muted
        if (!osdSinkInitialized) {
            osdSinkInitialized = true
            osdLastSinkVolume = volume
            osdLastSinkMuted = muted
            return
        }
        if (volume === osdLastSinkVolume && muted === osdLastSinkMuted) return
        osdLastSinkVolume = volume
        osdLastSinkMuted = muted
        revealSystemOsd("volume", muted ? "Sound muted" : "Volume", volume, muted)
    }

    function updateOsdSource() {
        if (!osdSourceAudio) {
            osdSourceInitialized = false
            return
        }
        let volume = Math.round(osdSourceAudio.volume * 100)
        let muted = osdSourceAudio.muted
        if (!osdSourceInitialized) {
            osdSourceInitialized = true
            osdLastSourceVolume = volume
            osdLastSourceMuted = muted
            return
        }
        if (volume === osdLastSourceVolume && muted === osdLastSourceMuted) return
        osdLastSourceVolume = volume
        osdLastSourceMuted = muted
        revealSystemOsd("microphone", muted ? "Microphone muted" : "Microphone", volume, muted)
    }

    function openNotificationReply() {
        if (!notificationCanReply) return
        notificationReplyOpen = true
        notificationTimeout.stop()
        notificationFocusDelay.restart()
    }

    function cancelNotificationReply() {
        notificationReplyOpen = false
        notificationFocusDelay.stop()
        notificationPopup.replyInput.text = ""
        notificationTimeout.restart()
    }

    function blockCalendarUntilPointerLeaves() {
        if (calendarHoverHandler.hovered)
            calendarHoverArmed = false
    }

    function openCalendar() {
        if (recordingPanelVisible || notificationReplyOpen) return
        calendarCloseDelay.stop()
        hideSystemOsd()
        dismissActiveNotification()
        mediaWidget.expanded = false
        settingsPanel.isOpen = false
        selectedDateKey = todayKey
        displayedMonth = new Date(now.getFullYear(), now.getMonth(), 1)
        pendingMonthSteps = 0
        refreshCalendar()
        expanded = true
    }

    function sendNotificationReply() {
        let reply = notificationPopup.replyInput.text.trim()
        let notification = activeNotification
        if (!notification || !notification.hasInlineReply || reply === "") return

        notificationTimeout.stop()
        notificationReplyOpen = false
        notificationFocusDelay.stop()
        notificationPopup.replyInput.text = ""
        blockCalendarUntilPointerLeaves()
        activeNotification = null
        notification.sendInlineReply(reply)
        Qt.callLater(() => {
            try {
                if (notification && notification.tracked)
                    notification.dismiss()
            } catch (error) {
                // The application already closed the notification after receiving the reply.
            }
        })
    }

    function invokeNotificationAction(action) {
        if (!action || !activeNotification) return
        let notification = activeNotification
        notificationTimeout.stop()
        blockCalendarUntilPointerLeaves()
        activeNotification = null
        notificationReplyOpen = false
        notificationFocusDelay.stop()
        action.invoke()
        Qt.callLater(() => {
            try {
                if (notification && notification.tracked)
                    notification.dismiss()
            } catch (error) {
                // The application already closed the notification after the action.
            }
        })
    }

    function openActiveNotification() {
        if (notificationDefaultAction) {
            invokeNotificationAction(notificationDefaultAction)
        } else if (activeNotificationSource) {
            themeRoot.openNotificationSource(activeNotificationSource)
            dismissActiveNotification()
        }
    }

    function dismissActiveNotification() {
        let notification = activeNotification
        if (!notification) return
        notificationTimeout.stop()
        blockCalendarUntilPointerLeaves()
        activeNotification = null
        notificationReplyOpen = false
        notificationFocusDelay.stop()
        notificationPopup.replyInput.text = ""
        Qt.callLater(() => {
            try {
                if (notification && notification.tracked)
                    notification.dismiss()
            } catch (error) {
                // The application already closed the notification.
            }
        })
    }

    function expireActiveNotification() {
        const notification = activeNotification
        if (!notification) return

        notificationTimeout.stop()
        blockCalendarUntilPointerLeaves()
        activeNotification = null
        notificationReplyOpen = false
        notificationFocusDelay.stop()
        notificationPopup.replyInput.text = ""
        notification.expire()
    }

    width: recordingPanelVisible ? 256
        : (expanded ? 640 : (notificationVisible ? 380 : (systemOsdVisible ? 290 : 68)))
    height: targetHeight
    radius: recordingPanelVisible ? 27
        : (expanded ? 34 : (notificationVisible ? 26 : (systemOsdVisible ? 26 : 16)))
    readonly property bool usesPanelGlass: themeRoot.panelBlurEnabled && !recordingPanelVisible
        && (expanded || (!notificationVisible && !systemOsdVisible))
    color: recordingPanelVisible ? "#000000"
        : (usesPanelGlass
            ? (expanded ? themeRoot.panelGlassColor : themeRoot.compactIslandGlassColor)
            : themeRoot.panelSurfaceColor)
    border.width: recordingPanelVisible ? 1 : 0
    border.color: "#686868"
    clip: true
    onTargetHeightChanged: hostWindow.reserveIslandHeight(targetHeight)
    Component.onCompleted: hostWindow.reserveIslandHeight(targetHeight)
    Behavior on width {
        enabled: !island.recordingPanelVisible && !themeRoot.recordingModeChanging
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }
    Behavior on height { enabled: !island.recordingPanelVisible && !themeRoot.recordingModeChanging; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    Behavior on radius { enabled: !island.recordingPanelVisible && !themeRoot.recordingModeChanging; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: island.now = new Date()
    }

    Timer {
        id: notificationTimeout
        interval: 5000
        onTriggered: island.expireActiveNotification()
    }

    Timer {
        id: notificationFocusDelay
        interval: 50
        onTriggered: {
            if (!island.notificationReplyOpen) return
            notificationPopup.replyInput.forceActiveFocus(Qt.MouseFocusReason)
        }
    }

    Timer {
        id: systemOsdHideTimer
        interval: island.systemOsdKind === "battery" ? 4000 : 1000
        onTriggered: island.systemOsdVisible = false
    }

    Connections {
        target: island.osdSinkAudio
        ignoreUnknownSignals: true
        function onVolumeChanged() { island.updateOsdSink() }
        function onMutedChanged() { island.updateOsdSink() }
    }

    Connections {
        target: island.osdSourceAudio
        ignoreUnknownSignals: true
        function onVolumeChanged() { island.updateOsdSource() }
        function onMutedChanged() { island.updateOsdSource() }
    }

    onOsdSinkAudioChanged: Qt.callLater(updateOsdSink)
    onOsdSourceAudioChanged: Qt.callLater(updateOsdSource)

    Process {
        command: ["perl", Quickshell.shellPath("brightness-monitor.pl")]
        running: true
        stdout: SplitParser {
            onRead: data => {
                let value = parseInt(data.trim())
                if (isNaN(value)) return
                if (!island.osdBrightnessInitialized) {
                    island.osdBrightnessInitialized = true
                    island.osdLastBrightness = value
                    return
                }
                if (value === island.osdLastBrightness) return
                island.osdLastBrightness = value
                island.revealSystemOsd("brightness", "Brightness", value, false)
            }
        }
    }

    Process {
        command: ["perl", Quickshell.shellPath("lock-key-monitor.pl")]
        running: true
        stdout: SplitParser {
            onRead: data => {
                let match = data.trim().match(/^(capslock|numlock) ([01])$/)
                if (match)
                    island.revealLockKey(match[1], match[2] === "1")
            }
        }
    }

    Process {
        command: ["niri", "msg", "--json", "event-stream"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                try {
                    let event = JSON.parse(data)
                    let changed = event.KeyboardLayoutsChanged
                    if (changed && changed.keyboard_layouts) {
                        let layouts = changed.keyboard_layouts
                        island.osdLayoutNames = layouts.names || []
                        island.osdLayoutInitialized = true
                        island.osdLastLayoutIndex = layouts.current_idx
                        return
                    }

                    let switched = event.KeyboardLayoutSwitched
                    if (!switched) return
                    let index = switched.idx
                    if (!island.osdLayoutInitialized) {
                        island.osdLayoutInitialized = true
                        island.osdLastLayoutIndex = index
                        return
                    }
                    if (index === island.osdLastLayoutIndex) return
                    island.osdLastLayoutIndex = index
                    let name = index >= 0 && index < island.osdLayoutNames.length
                        ? island.osdLayoutNames[index] : "Unknown"
                    island.revealKeyboardLayout(name)
                } catch (error) {
                    // Ignore unrelated or partial IPC messages.
                }
            }
        }
    }

    Connections {
        target: island.activeNotification
        ignoreUnknownSignals: true
        function onClosed(reason) {
            island.blockCalendarUntilPointerLeaves()
            island.activeNotification = null
            island.notificationReplyOpen = false
            notificationFocusDelay.stop()
            notificationPopup.replyInput.text = ""
            notificationTimeout.stop()
        }
    }

    Text {
        anchors.centerIn: parent
        color: "#ffffff"
        font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 16

        text: Qt.formatTime(island.now, "HH:mm")
        opacity: island.recordingPanelVisible || island.expanded
            || island.notificationVisible || island.systemOsdVisible ? 0 : 1
        Behavior on opacity { enabled: !island.recordingPanelVisible && !themeRoot.recordingModeChanging; NumberAnimation { duration: 140 } }
    }

    Item {
        anchors.fill: parent
        opacity: island.systemOsdVisible && !island.expanded
            && !island.notificationVisible ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

        Text {
            anchors { left: parent.left; leftMargin: 18 }
            y: 8
            text: island.systemOsdTitle
            visible: island.systemOsdKind !== "language" && island.systemOsdKind !== "keylock"
            color: "#ffffff"
            font.family: ShellTheme.fontFamily
            font.bold: true
            font.pixelSize: 14
        }

        Text {
            anchors { right: parent.right; rightMargin: 18 }
            y: 8
            text: island.systemOsdMuted ? "Off" : island.systemOsdValue + "%"
            visible: island.systemOsdKind !== "language" && island.systemOsdKind !== "keylock"
            color: island.systemOsdMuted ? "#777777" : "#ffffff"
            font.family: ShellTheme.fontFamily
            font.bold: true
            font.pixelSize: 13
        }

        Text {
            anchors {
                fill: parent
                leftMargin: 18
                rightMargin: 18
            }
            visible: island.systemOsdKind === "language" || island.systemOsdKind === "keylock"
            text: island.systemOsdKind === "keylock"
                ? island.systemOsdTitle + (island.systemOsdMuted ? " Off" : " On")
                : island.systemOsdDetail
            color: island.systemOsdKind === "keylock" && island.systemOsdMuted
                ? "#777777" : "#ffffff"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            font.family: ShellTheme.fontFamily
            font.bold: true
            font.pixelSize: 14
        }

        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                leftMargin: 18
                rightMargin: 18
                bottomMargin: 11
            }
            height: 8
            radius: 4
            color: "#252525"
            clip: true
            visible: island.systemOsdKind !== "language" && island.systemOsdKind !== "keylock"

            Rectangle {
                width: island.systemOsdMuted ? 0
                    : parent.width * island.systemOsdValue / 100
                height: parent.height
                radius: parent.radius
                color: island.systemOsdKind === "battery"
                    ? (island.systemOsdValue <= 5 ? "#ed414b" : "#f0c45e")
                    : themeRoot.accentColor
            }
        }
    }

    NotificationPopup {
        id: notificationPopup
        hostIsland: island
        themeRoot: island.themeRoot
    }

    MouseArea {
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        anchors.fill: parent
        enabled: !island.expanded && !island.notificationVisible
            && !island.systemOsdVisible && island.calendarHoverArmed
            && !island.recordingPanelVisible
        onClicked: island.openCalendar()
    }

    HoverHandler {
        id: calendarHoverHandler
        cursorShape: Qt.ArrowCursor
        onHoveredChanged: {
            if (hovered && island.expanded) {
                calendarCloseDelay.stop()
            } else if (!hovered) {
                island.calendarHoverArmed = true
                if (island.expanded) calendarCloseDelay.restart()
            }
        }
    }

    RecordingControls {
        anchors.centerIn: parent
        themeRoot: island.themeRoot
        visible: island.recordingPanelVisible
    }

    Timer {
        id: calendarCloseDelay
        interval: 120
        onTriggered: {
            if (!calendarHoverHandler.hovered && !island.calendarEditorOpen)
                island.expanded = false
        }
    }

    Row {
        id: calendarRow
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 18 }
        height: island.calendarHeight - 36
        spacing: 13
        opacity: island.expanded ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 220 } }

        Rectangle {
            width: 373
            height: parent.height
            radius: 28
            color: themeRoot.panelCardColor

            Text {
                anchors { top: parent.top; left: parent.left; right: calendarNavigation.left; topMargin: 20; leftMargin: 21; rightMargin: 6 }
                text: island.displayedMonth.getFullYear() === island.now.getFullYear()
                      && island.displayedMonth.getMonth() === island.now.getMonth()
                      ? island.dateTitle()
                      : Qt.formatDate(island.displayedMonth, "MMMM yyyy")
                color: "#ffffff"
                opacity: calendarGrid.opacity
                elide: Text.ElideRight
                font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 18
            }

            Text {
                id: calendarClock
                anchors { top: parent.top; right: parent.right; topMargin: 20; rightMargin: 21 }
                text: Qt.formatTime(island.now, "HH:mm")
                color: "#ffffff"
                font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 18
            }

            Row {
                id: calendarNavigation
                anchors { right: calendarClock.left; verticalCenter: calendarClock.verticalCenter; rightMargin: 13 }
                spacing: 5

                Repeater {
                    model: [-1, 1]
                    Item {
                        required property int modelData
                        width: 23; height: 28

                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData < 0 ? "‹" : "›"
                            color: "#ffffff"
                            font.family: ShellTheme.fontFamily; font.pixelSize: 29
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: island.changeCalendarMonth(parent.modelData)
                        }
                    }
                }
            }

            Row {
                id: calendarWeekdays
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 62; leftMargin: 21; rightMargin: 21 }
                spacing: 7

                Repeater {
                    model: island.weekdayNames
                    Text {
                        required property string modelData
                        width: (calendarWeekdays.width - 42) / 7
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: "#6f6f6f"
                        font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 15
                    }
                }
            }

            Grid {
                id: calendarGrid
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 87; leftMargin: 21; rightMargin: 21 }
                columns: 7
                columnSpacing: 7
                rowSpacing: 5
                transform: Translate { id: calendarSlide }

                SequentialAnimation {
                    id: monthTransition
                    onStopped: Qt.callLater(() => island.startNextMonthTransition())

                    ParallelAnimation {
                        NumberAnimation {
                            target: calendarSlide; property: "x"
                            from: 0; to: -18 * island.monthTransitionDirection
                            duration: 140; easing.type: Easing.InCubic
                        }
                        NumberAnimation {
                            target: calendarGrid; property: "opacity"
                            from: 1; to: 0; duration: 140
                        }
                    }

                    ScriptAction {
                        script: {
                            island.displayedMonth = new Date(
                                island.displayedMonth.getFullYear(),
                                island.displayedMonth.getMonth() + island.monthTransitionDirection, 1)
                            calendarSlide.x = 18 * island.monthTransitionDirection
                        }
                    }

                    ParallelAnimation {
                        NumberAnimation {
                            target: calendarSlide; property: "x"
                            from: 18 * island.monthTransitionDirection; to: 0
                            duration: 180; easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: calendarGrid; property: "opacity"
                            from: 0; to: 1; duration: 180
                        }
                    }
                }

                Repeater {
                    model: island.calendarDays
                    Item {
                        id: calendarDay
                        required property var modelData
                        width: (calendarGrid.width - 42) / 7
                        height: 28

                        Rectangle {
                            id: calendarDayCircle
                            anchors.centerIn: parent
                            width: 28; height: 28; radius: width / 2
                            color: calendarDay.modelData.isToday
                                   ? themeRoot.accentColor
                                   : (calendarDay.modelData.key === island.selectedDateKey
                                      || calendarDayMouse.containsMouse ? "#303030" : "transparent")
                        }

                        Text {
                            anchors.centerIn: calendarDayCircle
                            text: calendarDay.modelData.number
                            color: calendarDay.modelData.isToday
                                   ? "#050505"
                                   : (calendarDay.modelData.inCurrentMonth ? "#ffffff" : "#686868")
                            font.family: ShellTheme.fontFamily
                            font.weight: Font.Medium
                            font.pixelSize: 16
                        }

                        Rectangle {
                            visible: calendarDay.modelData.hasEvents
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 22
                            width: 4; height: 4; radius: 2
                            color: calendarDay.modelData.isToday ? "#050505" : "#ffffff"
                        }

                        MouseArea {
                            id: calendarDayMouse
                            cursorShape: Qt.PointingHandCursor
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: calendarDay.modelData.inCurrentMonth
                            onClicked: island.selectedDateKey = calendarDay.modelData.key
                        }
                    }
                }
            }
        }

        Rectangle {
            width: 218
            height: parent.height
            radius: 28
            color: themeRoot.panelCardColor

            Text {
                id: tasksTitle
                anchors { top: parent.top; left: parent.left; topMargin: 20; leftMargin: 21 }
                text: island.calendarEditorOpen ? "New task" : (island.calendarError === "" ? "Tasks" : "Tasks · offline")
                color: island.calendarEditorOpen || island.calendarError === "" ? "#ffffff" : "#f0c45e"
                font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 18
            }

            Column {
                anchors { top: tasksTitle.bottom; left: parent.left; right: parent.right; topMargin: 11; leftMargin: 13; rightMargin: 13 }
                spacing: 9
                visible: !island.calendarEditorOpen

                Repeater {
                    model: island.calendarTasks
                    Rectangle {
                        id: taskRow
                        required property int index
                        required property var modelData
                        width: parent.width; height: 30; radius: 15
                        color: themeRoot.panelBlurEnabled ? "#66000000" : "#000000"
                        opacity: 0
                        transform: Translate { id: taskRise; y: 6 }

                        function reveal() {
                            taskAppear.restart()
                        }

                        Component.onCompleted: {
                            if (island.expanded) reveal()
                        }

                        Connections {
                            target: island
                            function onExpandedChanged() {
                                if (island.expanded) {
                                    taskRow.reveal()
                                } else {
                                    taskAppear.stop()
                                    taskRow.opacity = 0
                                    taskRise.y = 6
                                }
                            }
                        }

                        SequentialAnimation {
                            id: taskAppear
                            PauseAnimation { duration: taskRow.index * 45 }
                            ParallelAnimation {
                                NumberAnimation {
                                    target: taskRow; property: "opacity"
                                    from: 0; to: 1; duration: 220
                                    easing.type: Easing.OutCubic
                                }
                                NumberAnimation {
                                    target: taskRise; property: "y"
                                    from: 6; to: 0; duration: 260
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        Text {
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 13 }
                            width: 120
                            text: parent.modelData.title
                            elide: Text.ElideRight
                            color: "#ffffff"
                            font.family: ShellTheme.fontFamily; font.weight: Font.Medium; font.pixelSize: 14
                        }
                        Text {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 13 }
                            text: parent.modelData.time
                            color: "#ffffff"
                            font.family: ShellTheme.fontFamily; font.weight: Font.Medium; font.pixelSize: 14
                        }
                    }
                }
            }

            Text {
                anchors { top: tasksTitle.bottom; left: parent.left; topMargin: 16; leftMargin: 21 }
                visible: !island.calendarEditorOpen && island.calendarTasks.length === 0
                text: island.calendarError === "" ? "No tasks" : "Calendar unavailable"
                color: "#777777"
                font.family: ShellTheme.fontFamily; font.pixelSize: 14
            }

            Button {
                id: newCalendarEvent
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 13 }
                height: 28
                visible: island.calendarConfigured && !island.calendarEditorOpen
                text: "new task"
                font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 14
                onClicked: island.calendarEditorOpen = true

                contentItem: Text {
                    text: newCalendarEvent.text
                    font: newCalendarEvent.font
                    color: "#ffffff"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                background: Rectangle {
                    radius: height / 2
                    color: "#303030"
                }

                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }

            Loader {
                id: calendarEditor
                anchors { top: tasksTitle.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 13 }
                active: island.calendarEditorOpen
                onLoaded: Qt.callLater(() => {
                    if (calendarEditor.item) calendarEditor.item.focusTitle()
                })
                sourceComponent: CalendarEventEditor {
                    dateKey: island.selectedDateKey
                    accentColor: themeRoot.accentColor
                    onSubmitted: (title, start, end) => island.openNewCalendarEvent(title, start, end)
                    onCanceled: island.closeCalendarEditor()
                }
            }
        }
    }

    NotificationHistoryPanel {
        id: calendarHistory
        anchors { top: calendarRow.bottom; left: calendarRow.left; right: calendarRow.right }
        anchors.topMargin: island.calendarHistoryGap
        height: Math.max(0, island.height - y - 18)
        visible: island.expanded && height > 0 && entries.length > 0
        embedded: true
        entries: themeRoot.notificationHistory
        resolveSource: entry => themeRoot.notificationSource(entry.desktopEntry, entry.app)
        accentColor: themeRoot.accentColor
        cardColor: themeRoot.panelCardColor
        onToggleExpandedRequested: expanded = !expanded
        onSourceRequested: source => {
            island.expanded = false
            themeRoot.openNotificationSource(source)
        }
        onClearRequested: {
            themeRoot.clearNotificationHistory()
            expanded = false
        }
    }
}
