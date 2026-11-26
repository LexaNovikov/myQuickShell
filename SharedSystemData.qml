import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: sharedData
    property var calendarEvents: []
    property bool calendarConfigured: false
    property string calendarError: ""
    property real memoryUsedGiB: 0
    property int processorUsage: 0
    property bool batteryPresent: false
    property int batteryPercent: 0
    property string batteryStatus: "unknown"
    property int batteryMinutes: -1
    property int batteryHealth: 0
    property string powerProfile: "balanced"
    property string systemStatsError: ""
    signal batterySample(bool present, int percent, string status)

    function refreshCalendar() {
        if (!calendarQuery.running) calendarQuery.running = true
    }

    function refreshStats() {
        if (!statsQuery.running) statsQuery.running = true
    }

    property Process calendarQuery: Process {
        command: [Quickshell.shellPath("google-calendar.pl")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const response = JSON.parse(this.text.trim())
                    sharedData.calendarConfigured = response.configured === true
                    if (Array.isArray(response.events)) sharedData.calendarEvents = response.events
                    sharedData.calendarError = response.error || ""
                    if (response.error) calendarRetry.restart()
                    else calendarRetry.stop()
                } catch (error) {
                    sharedData.calendarError = "Could not read calendar"
                    calendarRetry.restart()
                    console.warn("Calendar response is invalid:", error)
                }
            }
        }
    }

    property Timer calendarRetry: Timer {
        interval: 10000
        onTriggered: sharedData.refreshCalendar()
    }

    property Timer calendarRefresh: Timer {
        interval: 300000
        running: true
        repeat: true
        onTriggered: sharedData.refreshCalendar()
    }

    property Process statsQuery: Process {
        command: [Quickshell.shellPath("system-stats.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                const values = this.text.trim().split("|")
                if (values.length < 8) {
                    sharedData.systemStatsError = "System data unavailable"
                    return
                }
                const memory = parseFloat(values[0])
                const processor = parseInt(values[1])
                const percent = parseInt(values[3])
                if (isNaN(memory) || isNaN(processor) || isNaN(percent)) {
                    sharedData.systemStatsError = "System data unavailable"
                    return
                }
                sharedData.memoryUsedGiB = memory
                sharedData.processorUsage = processor
                sharedData.batteryPresent = values[2] === "1"
                sharedData.batteryPercent = percent
                sharedData.batteryStatus = values[4] || "unknown"
                sharedData.batteryMinutes = parseInt(values[5])
                sharedData.batteryHealth = parseInt(values[6]) || 0
                sharedData.powerProfile = values[7] || "balanced"
                sharedData.systemStatsError = ""
                sharedData.batterySample(sharedData.batteryPresent, percent, sharedData.batteryStatus)
            }
        }
    }

    property Timer statsRefresh: Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: sharedData.refreshStats()
    }
}
