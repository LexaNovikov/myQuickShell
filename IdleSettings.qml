pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: idleSettings

    readonly property var defaults: ({dim: 3, displayOff: 5, lock: 10, suspend: 15})
    readonly property int maximumMinutes: 1440
    property var minutes: defaults
    property bool loaded: false
    // Keep reactive enabled checks in QML. IdleMonitor.enabled can change
    // during post-reload initialization without updating dependent bindings.
    property bool dimIdle: false
    property bool offIdle: false
    readonly property bool displayOff: loaded && minutes.displayOff > 0 && offIdle

    function validMinutes(value) {
        return Number.isInteger(value) && value >= 0 && value <= maximumMinutes
    }

    function setMinutes(action, value) {
        if (!Object.keys(defaults).includes(action) || !validMinutes(value) || minutes[action] === value)
            return

        const updated = Object.assign({}, minutes)
        updated[action] = value
        minutes = updated
        settingsFile.setText(JSON.stringify(updated, null, 2))
    }

    FileView {
        id: settingsFile
        path: Quickshell.shellPath("idle-settings.json")
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }

    Component.onCompleted: {
        try {
            const saved = JSON.parse(settingsFile.text() || "{}")
            const restored = Object.assign({}, defaults)
            for (const action of Object.keys(defaults)) {
                if (validMinutes(saved[action])) restored[action] = saved[action]
            }
            minutes = restored
        } catch (error) {
            console.warn("Could not read idle settings:", error)
        }
        loaded = true
    }

    IdleMonitor {
        id: dimMonitor
        enabled: idleSettings.loaded && idleSettings.minutes.dim > 0
        timeout: Math.max(1, idleSettings.minutes.dim) * 60
        onIsIdleChanged: idleSettings.dimIdle = isIdle
        onEnabledChanged: if (!enabled) idleSettings.dimIdle = false
    }

    IdleMonitor {
        id: offMonitor
        enabled: idleSettings.loaded && idleSettings.minutes.displayOff > 0
        timeout: Math.max(1, idleSettings.minutes.displayOff) * 60
        onIsIdleChanged: idleSettings.offIdle = isIdle
        onEnabledChanged: if (!enabled) idleSettings.offIdle = false
    }

    IdleMonitor {
        id: lockMonitor
        enabled: idleSettings.loaded && idleSettings.minutes.lock > 0
        timeout: Math.max(1, idleSettings.minutes.lock) * 60
        onIsIdleChanged: {
            if (isIdle) {
                sessionAction.lockPending = true
                Qt.callLater(sessionAction.applyPending)
            }
        }
    }

    IdleMonitor {
        id: suspendMonitor
        enabled: idleSettings.loaded && idleSettings.minutes.suspend > 0
        timeout: Math.max(1, idleSettings.minutes.suspend) * 60
        onIsIdleChanged: {
            if (isIdle) {
                sessionAction.suspendPending = true
                Qt.callLater(sessionAction.applyPending)
            }
        }
    }

    Process {
        id: sessionAction
        property bool lockPending: false
        property bool suspendPending: false

        function applyPending() {
            if (running) return

            const suspend = suspendPending && suspendMonitor.enabled && suspendMonitor.isIdle
            const lock = lockPending && lockMonitor.enabled && lockMonitor.isIdle
                && !(suspendMonitor.enabled && suspendMonitor.isIdle)
            suspendPending = false
            lockPending = false
            if (!suspend && !lock) return

            command = [Quickshell.shellPath("session-action.sh"), suspend ? "lock-and-suspend" : "lock"]
            running = true
        }

        onExited: Qt.callLater(applyPending)
    }

    Process {
        id: displayPower
        property bool requestedOff: false

        function sync() {
            if (running || requestedOff === idleSettings.displayOff) return

            requestedOff = idleSettings.displayOff
            command = ["niri", "msg", "action", requestedOff ? "power-off-monitors" : "power-on-monitors"]
            running = true
        }

        onStarted: console.info("Idle display power:", requestedOff ? "off" : "on")
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("Idle display power command failed:", exitCode, exitStatus)
            Qt.callLater(sync)
        }
    }

    onDimIdleChanged: console.info("Idle dim:", dimIdle)
    onDisplayOffChanged: displayPower.sync()

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            required property var modelData
            screen: modelData
            visible: idleSettings.loaded && idleSettings.minutes.dim > 0
                && idleSettings.dimIdle && !idleSettings.displayOff
            anchors { top: true; bottom: true; left: true; right: true }
            color: "#99000000"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-idle-dim"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}
        }
    }
}
