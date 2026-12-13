//@ pragma UseQApplication
import QtQuick
import QtQuick.Effects
import Quickshell
import QtQuick.Controls
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.Notifications
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Quickshell.Wayland
import "theme"

ShellRoot {
    id: shellRoot
    property string accentColor: "#25d8a3"
    property bool panelBlurEnabled: false
    property bool panelAccentBackground: false
    readonly property color panelAccentTone: accentColor
    readonly property color panelSurfaceColor: Qt.rgba(
        panelAccentBackground ? panelAccentTone.r * 0.38 : 0,
        panelAccentBackground ? panelAccentTone.g * 0.38 : 0,
        panelAccentBackground ? panelAccentTone.b * 0.38 : 0,
        panelBlurEnabled ? 0.48 : 1)
    // Keep the glass distinct from its cards even over a black window.
    readonly property real panelGlassGray: 0.14
    readonly property real panelGlassAccentMix: panelAccentBackground ? 0.22 : 0
    readonly property color panelGlassColor: Qt.rgba(
        panelGlassGray + (panelAccentTone.r - panelGlassGray) * panelGlassAccentMix,
        panelGlassGray + (panelAccentTone.g - panelGlassGray) * panelGlassAccentMix,
        panelGlassGray + (panelAccentTone.b - panelGlassGray) * panelGlassAccentMix,
        0.52)
    readonly property color compactIslandGlassColor: Qt.rgba(0.025, 0.025, 0.025, 0.78)
    readonly property color panelCardColor: panelBlurEnabled ? Qt.rgba(0, 0, 0, 0.40) : "#161616"
    readonly property color panelInsetColor: panelBlurEnabled ? Qt.rgba(0, 0, 0, 0.24) : "#000000"
    readonly property color panelInsetHoverColor: panelBlurEnabled ? Qt.rgba(0, 0, 0, 0.37) : "#080808"
    readonly property color panelTrackColor: panelBlurEnabled ? panelInsetColor : "#050505"
    readonly property color panelFieldColor: panelBlurEnabled ? panelInsetColor : "#090909"
    readonly property color panelPopupColor: panelBlurEnabled ? Qt.rgba(0, 0, 0, 0.45) : "#080808"
    property string selectedWallpaper: ""
    property string wallpaperDirectory: ""
    property string resolvedWallpaperDirectory: ""
    property var wallpapers: []
    property string wallpaperDirectoryError: ""
    readonly property bool wallpaperCatalogBusy: wallpaperCatalog.running
    signal wallpaperCatalogFinished(bool success)
    readonly property bool wallpaperApplyBusy: wallpaperApplyCommand.running
    property bool smartPaletteEnabled: false
    property var personalizationSettings: ({})
    property bool nightModeForced: false
    property bool nightModeScheduleEnabled: false
    property int nightModeTemperature: 5600
    property string nightModeFrom: "21:00:00"
    property string nightModeTo: "07:00:00"
    property alias idleSettings: idleSettings
    property bool doNotDisturb: false
    property bool notificationSoundEnabled: false
    property var notificationHistory: []
    property bool wifiEnabled: false
    property string wifiSsid: ""
    property string wifiConnection: ""
    property bool bluetoothEnabled: false
    property string bluetoothCurrentName: ""
    property string selectedPlayer: ""
    readonly property var mediaPlayers: Mpris.players.values
    readonly property MprisPlayer activePlayer: {
        const players = mediaPlayers
        if (selectedPlayer !== "") {
            const name = "org.mpris.MediaPlayer2." + selectedPlayer
            return players.find(player => player.dbusName === name)
                || players.find(player => player.dbusName.startsWith(name + "."))
                || null
        }
        return players.find(player => player.isPlaying)
            || players.find(player => player.playbackState === MprisPlaybackState.Paused)
            || players[0] || null
    }
    property bool regionRecordingActive: false
    property bool regionRecordingSelecting: false
    property bool regionRecordingStopping: false
    property string regionRecordingPath: ""
    property string regionRecordingMessage: ""
    property string regionRecordingGeometry: ""
    property double regionRecordingStartedAt: 0
    property bool regionMicEnabled: false
    property bool regionSystemAudioEnabled: false
    property bool regionMicPending: false
    property bool regionSystemAudioPending: false
    property bool recordingModeChanging: false
    readonly property string recordingPanelScreenName: {
        const match = /^(-?\d+),(-?\d+) (\d+)x(\d+)$/.exec(regionRecordingGeometry)
        if (!match) return ""
        const capture = { x: Number(match[1]), y: Number(match[2]),
            width: Number(match[3]), height: Number(match[4]) }
        const screens = Array.from(Quickshell.screens)
        const selected = screens.find(screen =>
            capture.x < screen.x + screen.width && capture.x + capture.width > screen.x
            && capture.y < screen.y + screen.height && capture.y + capture.height > screen.y)
        if (!selected) return ""
        for (const screen of [selected, ...screens.filter(item => item !== selected)]) {
            const rect = { x: screen.x + Math.round((screen.width - 256) / 2),
                y: screen.y + 6, width: 256, height: 54 }
            if (rect.x < screen.x + 8 || rect.x + rect.width > screen.x + screen.width - 8
                    || rect.y + rect.height > screen.y + screen.height - 6) continue
            if (rect.x < capture.x + capture.width && rect.x + rect.width > capture.x
                    && rect.y < capture.y + capture.height && rect.y + rect.height > capture.y)
                continue
            return screen.name
        }
        return ""
    }
    function setRecordingActive(active) {
        if (regionRecordingActive === active) return
        recordingModeChanging = true
        regionRecordingActive = active
        recordingModeSettled.restart()
    }
    Timer {
        id: recordingModeSettled
        interval: 50
        onTriggered: shellRoot.recordingModeChanging = false
    }
    readonly property var primaryPanel: panelVariants.instances.length > 0
        ? panelVariants.instances[0] : null
    readonly property bool menuOpen: altTabSwitcher.shown || emojiPicker.shown
        || Array.from(panelVariants.instances).some(panel => panel.menuOpen)

    function saveNotificationSettings() {
        notificationSettingsFile.setText(JSON.stringify({
            doNotDisturb: doNotDisturb,
            soundEnabled: notificationSoundEnabled
        }))
    }

    function clearNotificationHistory() {
        notificationHistory = []
        notificationHistoryFile.setText("[]")
    }

    function isPrimaryPanel(panel) {
        return primaryPanel === panel
    }

    function selectPlayer(player) {
        selectedPlayer = player
        playerSourceFile.setText(player)
    }

    function toggleRegionRecording() {
        if (regionRecordingSelecting || regionRecordingStopping) return
        if (regionRecordingActive) {
            regionRecordingStopping = true
            regionRecordStop.running = true
            return
        }
        regionRecordingSelecting = true
        regionRecordingMessage = ""
        regionRecordStart.command = ["bash", Quickshell.shellPath("record-region.sh"), "start",
            regionMicEnabled ? "1" : "0", regionSystemAudioEnabled ? "1" : "0"]
        for (const panel of panelVariants.instances) {
            panel.controlCenterPanel.isOpen = false
            panel.player.expanded = false
            panel.centerIslandWidget.expanded = false
        }
        regionSelectionDelay.restart()
    }

    function setRegionAudio(kind, enabled) {
        if (!regionRecordingActive || regionRecordingStopping) return
        const process = kind === "mic" ? regionMicCommand : regionSystemAudioCommand
        if (process.running) return
        process.requestedEnabled = enabled
        process.command = ["bash", Quickshell.shellPath("record-region.sh"), "audio", kind,
            enabled ? "1" : "0"]
        if (kind === "mic") regionMicPending = true
        else regionSystemAudioPending = true
        process.running = true
    }

    function saveRecordingSettings() {
        recordingSettingsFile.setText(JSON.stringify({
            mic: regionMicEnabled,
            system: regionSystemAudioEnabled
        }))
    }

    function showRegionRecordingFeedback(title, detail) {
        if (regionRecordFeedback.running) return
        regionRecordFeedback.command = ["notify-send", "-a", "Запись экрана", "-t", "4500", title, detail]
        regionRecordFeedback.running = true
    }

    function recordNotification(notification) {
        const entry = {
            app: notification.appName || "Application",
            desktopEntry: notification.desktopEntry,
            summary: notification.summary || "",
            body: notification.body || "",
            time: Qt.formatDateTime(new Date(), "dd.MM HH:mm")
        }
        notificationHistory = [entry].concat(notificationHistory).slice(0, 50)
        notificationHistoryFile.setText(JSON.stringify(notificationHistory))
    }

    function notificationSource(desktopEntry, appName) {
        const id = typeof desktopEntry === "string" ? desktopEntry.trim() : ""
        const name = typeof appName === "string" ? appName.trim() : ""
        if (id === "" && name === "") return null

        const entries = DesktopEntries.applications.values
        const lookup = id || name
        const desktop = DesktopEntries.byId(lookup)
            || (id.endsWith(".desktop") ? DesktopEntries.byId(id.slice(0, -8)) : null)
            || (!id ? DesktopEntries.heuristicLookup(name)
                || entries.find(entry => entry.name.toLowerCase() === name.toLowerCase()) : null)
        const appIds = [lookup, desktop?.id, desktop?.startupClass]
            .filter(Boolean).map(value => value.toLowerCase())
        if (id.endsWith(".desktop")) appIds.push(id.slice(0, -8).toLowerCase())

        const windows = ToplevelManager.toplevels.values
        const matches = windows.filter(window => appIds.includes(window.appId.toLowerCase()))
        const window = matches.find(window => window.activated) || matches[0]
        if (window) return { window: window }
        return desktop ? { desktop: desktop } : null
    }

    function openNotificationSource(source) {
        if (source.window) source.window.activate()
        else if (source.desktop) source.desktop.execute()
    }

    function validAccent(value) {
        return typeof value === "string" && /^#[0-9a-fA-F]{6}$/.test(value)
    }

    function loadPersonalizationSettings() {
        try {
            const settings = JSON.parse(personalizationSettingsFile.text().trim() || "{}")
            personalizationSettings = settings
            ShellTheme.fontFamily = typeof settings.fontFamily === "string" && settings.fontFamily.trim()
                ? settings.fontFamily.trim() : ShellTheme.defaultFontFamily
            if (validAccent(settings.accent))
                accentColor = settings.accent.toLowerCase()
            selectedWallpaper = typeof settings.wallpaper === "string" ? settings.wallpaper : ""
            wallpaperDirectory = typeof settings.wallpaperDirectory === "string" ? settings.wallpaperDirectory : ""
            smartPaletteEnabled = settings.smartPalette === true
            panelBlurEnabled = settings.panelBlur === true
            panelAccentBackground = settings.panelAccentBackground === true
        } catch (error) {
            console.warn("Could not read personalization settings:", error)
        }
    }

    function savePersonalizationSettings() {
        personalizationSettingsFile.setText(JSON.stringify(Object.assign({}, personalizationSettings, {
            accent: accentColor,
            fontFamily: ShellTheme.fontFamily,
            wallpaper: selectedWallpaper,
            wallpaperDirectory: wallpaperDirectory,
            smartPalette: smartPaletteEnabled,
            panelBlur: panelBlurEnabled,
            panelAccentBackground: panelAccentBackground
        }), null, 2))
    }

    function refreshWallpapers(directory: string) {
        if (wallpaperCatalogBusy) return
        wallpaperDirectoryError = ""
        wallpaperCatalog.requestedDirectory = directory
        wallpaperCatalog.command = [Quickshell.shellPath("wallpaper-helper.sh"), "catalog", directory]
        wallpaperCatalog.running = true
    }

    function applyWallpaper(path: string) {
        if (wallpaperApplyBusy || wallpaperCatalogBusy || !wallpapers.includes(path)) return
        wallpaperDirectoryError = ""
        wallpaperApplyCommand.targetPath = path
        wallpaperApplyCommand.command = [Quickshell.shellPath("wallpaper-helper.sh"), "set",
            path, "", resolvedWallpaperDirectory]
        wallpaperApplyCommand.running = true
    }

    function updateAccentFromWallpaper(path: string) {
        if (!path || wallpaperAccentQuery.running) return
        wallpaperAccentQuery.targetPath = path
        wallpaperAccentQuery.command = [Quickshell.shellPath("wallpaper-helper.sh"), "accent",
            path, path.slice(0, path.lastIndexOf("/") + 1)]
        wallpaperAccentQuery.running = true
    }

    FileView {
        id: personalizationSettingsFile
        path: Quickshell.shellPath("personalization.json")
        blockLoading: true
        atomicWrites: true
        onSaveFailed: error => {
            shellRoot.wallpaperDirectoryError = "Could not save personalization settings"
        }
    }

    Process {
        id: wallpaperCatalog
        property string requestedDirectory: ""
        stdout: StdioCollector { id: wallpaperCatalogOutput }
        onExited: exitCode => {
            if (exitCode !== 0) {
                shellRoot.wallpaperDirectoryError = "Cannot open wallpaper folder"
                shellRoot.wallpaperCatalogFinished(false)
                return
            }

            const entries = wallpaperCatalogOutput.text.split("\0")
            shellRoot.resolvedWallpaperDirectory = entries.shift()
            entries.pop()
            const previous = shellRoot.wallpapers
            if (entries.length !== previous.length || entries.some((path, i) => path !== previous[i]))
                shellRoot.wallpapers = entries

            if (requestedDirectory !== shellRoot.wallpaperDirectory) {
                shellRoot.wallpaperDirectory = requestedDirectory
                shellRoot.savePersonalizationSettings()
            }
            shellRoot.wallpaperCatalogFinished(true)
        }
    }

    Process {
        id: wallpaperApplyCommand
        property string targetPath: ""
        stderr: StdioCollector { id: wallpaperApplyError }
        onExited: exitCode => {
            if (exitCode !== 0) {
                shellRoot.wallpaperDirectoryError = wallpaperApplyError.text.trim().split("\n").pop()
                    || "Could not apply wallpaper"
                return
            }
            shellRoot.selectedWallpaper = targetPath
            shellRoot.savePersonalizationSettings()
            if (shellRoot.smartPaletteEnabled)
                shellRoot.updateAccentFromWallpaper(targetPath)
        }
    }

    Process {
        id: wallpaperAccentQuery
        property string targetPath: ""
        stdout: StdioCollector { id: wallpaperAccentOutput }
        onExited: exitCode => {
            if (!shellRoot.smartPaletteEnabled) return
            if (targetPath !== shellRoot.selectedWallpaper) {
                Qt.callLater(() => shellRoot.updateAccentFromWallpaper(shellRoot.selectedWallpaper))
                return
            }

            const accent = wallpaperAccentOutput.text.trim()
            if (exitCode === 0 && shellRoot.validAccent(accent)) {
                shellRoot.accentColor = accent.toLowerCase()
                shellRoot.savePersonalizationSettings()
            }
        }
    }

    FileView {
        id: notificationSettingsFile
        path: Quickshell.shellPath("notification-settings.json")
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }

    FileView {
        id: notificationHistoryFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/quickshell-notification-history.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }

    FileView {
        id: playerSourceFile
        path: Quickshell.shellPath("player-source.txt")
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }

    FileView {
        id: recordingSettingsFile
        path: Quickshell.shellPath("recording-settings.json")
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }

    Component.onCompleted: {
        loadPersonalizationSettings()
        refreshWallpapers(wallpaperDirectory)
        selectedPlayer = playerSourceFile.text().trim()
        try {
            const settings = JSON.parse(notificationSettingsFile.text() || "{}")
            doNotDisturb = settings.doNotDisturb === true
            notificationSoundEnabled = settings.soundEnabled === true
        } catch (error) {
            console.warn("Could not read notification settings:", error)
        }
        try {
            const saved = JSON.parse(notificationHistoryFile.text() || "[]")
            if (Array.isArray(saved)) notificationHistory = saved.slice(0, 50)
        } catch (error) {
            console.warn("Could not read notification history:", error)
        }
        try {
            const settings = JSON.parse(recordingSettingsFile.text() || "{}")
            regionMicEnabled = settings.mic === true
            regionSystemAudioEnabled = settings.system === true
        } catch (error) {
            console.warn("Could not read recording settings:", error)
        }
        regionRecordStatus.running = true
    }

    IpcHandler {
        target: "recording"
        function toggle(): bool { shellRoot.toggleRegionRecording(); return true }
    }

    Timer {
        id: regionSelectionDelay
        interval: 350
        onTriggered: regionRecordStart.running = true
    }

    Process {
        id: regionRecordStart
        command: ["bash", Quickshell.shellPath("record-region.sh"), "start"]
        property string result: ""
        property string errorText: ""
        onRunningChanged: if (running) { result = ""; errorText = "" }
        stdout: StdioCollector { onStreamFinished: regionRecordStart.result = this.text.trim() }
        stderr: StdioCollector { onStreamFinished: regionRecordStart.errorText = this.text.trim() }
        onExited: (code, status) => {
            shellRoot.regionRecordingSelecting = false
            if (code === 0) {
                shellRoot.regionRecordingPath = result
                shellRoot.regionRecordingStartedAt = Date.now()
            } else if (code !== 2) {
                shellRoot.regionRecordingMessage = errorText || "Не удалось начать запись"
                shellRoot.showRegionRecordingFeedback("Не удалось начать запись", shellRoot.regionRecordingMessage)
            }
            regionRecordStatus.running = true
        }
    }

    Process {
        id: regionRecordStop
        command: ["bash", Quickshell.shellPath("record-region.sh"), "stop"]
        property string errorText: ""
        onRunningChanged: if (running) errorText = ""
        stderr: StdioCollector { onStreamFinished: regionRecordStop.errorText = this.text.trim() }
        onExited: (code, status) => {
            if (code === 0) {
                shellRoot.regionRecordingMessage = "Запись сохранена"
            }
            else {
                shellRoot.regionRecordingStopping = false
                shellRoot.regionRecordingMessage = errorText || "Не удалось остановить запись"
                shellRoot.showRegionRecordingFeedback("Не удалось остановить запись", shellRoot.regionRecordingMessage)
            }
            regionRecordStatus.running = true
        }
    }

    Process {
        id: regionRecordStatus
        command: ["bash", Quickshell.shellPath("record-region.sh"), "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const output = this.text.trim()
                if (output.startsWith("recording\t")) {
                    const fields = output.split("\t")
                    shellRoot.regionRecordingPath = fields[1] || ""
                    shellRoot.regionRecordingGeometry = fields[2] || ""
                    if (!shellRoot.regionMicPending) shellRoot.regionMicEnabled = fields[3] === "1"
                    if (!shellRoot.regionSystemAudioPending)
                        shellRoot.regionSystemAudioEnabled = fields[4] === "1"
                    const startedAt = Number(fields[5]) * 1000
                    if (startedAt > 0) shellRoot.regionRecordingStartedAt = startedAt
                    shellRoot.setRecordingActive(true)
                } else if (!shellRoot.regionRecordingSelecting) {
                    if (shellRoot.regionRecordingActive && shellRoot.regionRecordingStopping)
                        shellRoot.showRegionRecordingFeedback("Запись сохранена", shellRoot.regionRecordingPath)
                    if (shellRoot.regionRecordingActive && !shellRoot.regionRecordingStopping
                            && shellRoot.regionRecordingMessage === "")
                        shellRoot.regionRecordingMessage = "Запись прервалась"
                    shellRoot.setRecordingActive(false)
                    shellRoot.regionRecordingStopping = false
                }
            }
        }
    }

    Process { id: regionRecordFeedback }

    Process {
        id: regionMicCommand
        property bool requestedEnabled: false
        property string errorText: ""
        onRunningChanged: if (running) errorText = ""
        stderr: StdioCollector { onStreamFinished: regionMicCommand.errorText = this.text.trim() }
        onExited: (code, status) => {
            shellRoot.regionMicPending = false
            if (code === 0) {
                shellRoot.regionMicEnabled = requestedEnabled
                shellRoot.saveRecordingSettings()
            } else {
                shellRoot.showRegionRecordingFeedback("Микрофон недоступен",
                    errorText || "Не удалось изменить звук записи")
            }
            regionRecordStatus.running = true
        }
    }

    Process {
        id: regionSystemAudioCommand
        property bool requestedEnabled: false
        property string errorText: ""
        onRunningChanged: if (running) errorText = ""
        stderr: StdioCollector { onStreamFinished: regionSystemAudioCommand.errorText = this.text.trim() }
        onExited: (code, status) => {
            shellRoot.regionSystemAudioPending = false
            if (code === 0) {
                shellRoot.regionSystemAudioEnabled = requestedEnabled
                shellRoot.saveRecordingSettings()
            } else {
                shellRoot.showRegionRecordingFeedback("Системный звук недоступен",
                    errorText || "Не удалось изменить звук записи")
            }
            regionRecordStatus.running = true
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: if (!regionRecordStatus.running && !regionRecordStart.running)
            regionRecordStatus.running = true
    }

    AltTabSwitcher {
        id: altTabSwitcher
        accentColor: shellRoot.accentColor
    }

    EmojiPicker {
        id: emojiPicker
        accentColor: shellRoot.accentColor
    }

    IdleSettings {
        id: idleSettings
    }

    NotificationServer {
        id: notificationServer
        keepOnReload: false
        persistenceSupported: false
        bodySupported: true
        imageSupported: true
        actionsSupported: true
        inlineReplySupported: true

        onNotification: notification => {
            shellRoot.recordNotification(notification)
            if (shellRoot.doNotDisturb) {
                notification.tracked = true
                notification.expire()
                return
            }
            if (shellRoot.notificationSoundEnabled && !notificationSound.running)
                notificationSound.running = true
            let panel = shellRoot.primaryPanel
            if (panel) panel.presentNotification(notification)
        }
    }

    Process {
        id: notificationSound
        command: ["pw-play", "/usr/share/sounds/freedesktop/stereo/message.oga"]
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    SharedSystemData {
        id: sharedSystemData
        onBatterySample: (present, percent, status) => {
            const panel = shellRoot.primaryPanel
            if (panel) panel.updateBatteryWarning(present, percent, status)
        }
    }

    Variants {
        id: panelVariants
        model: Quickshell.screens

        delegate: PanelWindow {
        property var modelData
        screen: modelData
        id: mainWindow
        property alias player: playerWidget
        property alias centerIslandWidget: island
        property alias controlCenterPanel: controlCenter
        readonly property bool menuOpen: controlCenter.isOpen || playerWidget.expanded
            || island.expanded || trayMenuPopup.visible
        readonly property bool recordingPanelVisible: shellRoot.regionRecordingActive
            && modelData && shellRoot.recordingPanelScreenName === modelData.name
        anchors { top: true; left: true; right: true }
        focusable: island.notificationCanReply || island.calendarEditorOpen
            || (controlCenter.isOpen
                && (controlCenter.wifiMenuOpen || controlCenter.nightModeMenuOpen
                    || controlCenter.personalizationMenuOpen))

        function presentNotification(notification) {
            island.presentNotification(notification)
        }

        function updateBatteryWarning(present, percent, status) {
            island.updateBatteryWarning(present, percent, status)
        }

        property int playerSurfaceHeight: 32
        property int islandSurfaceHeight: 32
        property int controlSurfaceHeight: 32

        function reservePlayerHeight(target) {
            if (target >= playerSurfaceHeight) {
                playerSurfaceShrink.stop()
                playerSurfaceHeight = target
            } else {
                playerSurfaceShrink.targetHeight = target
                playerSurfaceShrink.restart()
            }
        }

        function reserveIslandHeight(target) {
            if (target >= islandSurfaceHeight) {
                islandSurfaceShrink.stop()
                islandSurfaceHeight = target
            } else {
                islandSurfaceShrink.targetHeight = target
                islandSurfaceShrink.restart()
            }
        }

        function reserveControlHeight(target) {
            if (target >= controlSurfaceHeight) {
                controlSurfaceShrink.stop()
                controlSurfaceHeight = target
            } else {
                controlSurfaceShrink.targetHeight = target
                controlSurfaceShrink.restart()
            }
        }

        Timer {
            id: playerSurfaceShrink
            property int targetHeight: 32
            interval: 300
            onTriggered: mainWindow.playerSurfaceHeight = targetHeight
        }

        Timer {
            id: islandSurfaceShrink
            property int targetHeight: 32
            interval: 320
            onTriggered: mainWindow.islandSurfaceHeight = targetHeight
        }

        Timer {
            id: controlSurfaceShrink
            property int targetHeight: 32
            interval: 320
            onTriggered: mainWindow.controlSurfaceHeight = targetHeight
        }

        implicitHeight: {
            let ctrlHeight = controlSurfaceHeight > 32 ? controlWidget.y + controlSurfaceHeight + 20 : 0
            let playerHeight = playerSurfaceHeight > 32 ? playerWidget.y + playerSurfaceHeight + 20 : 0
            return Math.max(islandSurfaceHeight + 20, Math.max(ctrlHeight, playerHeight))
        }
        color: "transparent"
        exclusiveZone: 38
        mask: Region {
            item: island
            radius: island.radius

            Region {
                item: playerWidget.visible ? playerWidget : null
                radius: playerWidget.radius
            }

            Region {
                item: controlWidget.visible ? controlWidget : null
                radius: controlWidget.radius
            }

            Region {
                item: trayIsland
                radius: trayIsland.radius
            }
        }

        BackgroundEffect.blurRegion: Region {
            item: shellRoot.panelBlurEnabled ? island : null
            radius: island.radius
            Region {
                item: shellRoot.panelBlurEnabled && playerWidget.visible ? playerWidget : null
                radius: playerWidget.radius
            }
            Region {
                item: shellRoot.panelBlurEnabled && controlWidget.visible ? controlWidget : null
                radius: controlWidget.radius
            }
            Region {
                item: shellRoot.panelBlurEnabled && trayIsland.visible ? trayIsland : null
                radius: trayIsland.radius
            }
        }

        TrayMenu {
            id: trayMenuPopup
            accentColor: shellRoot.accentColor
        }

        Rectangle {
            anchors.fill: playerWidget
            radius: playerWidget.radius
            visible: playerWidget.visible
            opacity: playerWidget.opacity * (playerWidget.usesPanelGlass ? 0.35 : 1)
            Behavior on opacity { NumberAnimation { duration: 180 } }
            color: shellRoot.panelBlurEnabled ? Qt.rgba(0, 0, 0, 0.08) : shellRoot.panelSurfaceColor
            z: -1
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#66ffffff"
                shadowBlur: 0.65
                blurMax: 8
                shadowVerticalOffset: 0
                shadowHorizontalOffset: 0
            }
        }

        Rectangle {
            anchors.fill: island
            radius: island.radius
            opacity: island.usesPanelGlass ? 0.35 : 1
            Behavior on opacity { NumberAnimation { duration: 180 } }
            color: mainWindow.recordingPanelVisible ? "#000000"
                : (shellRoot.panelBlurEnabled ? Qt.rgba(0, 0, 0, 0.08) : shellRoot.panelSurfaceColor)
            z: -1
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#66ffffff"
                shadowBlur: 0.65
                blurMax: 8
                shadowVerticalOffset: 0
                shadowHorizontalOffset: 0
            }
        }

        Rectangle {
            anchors.fill: controlWidget
            radius: controlWidget.radius
            visible: controlWidget.visible
            opacity: controlWidget.usesPanelGlass ? 0.35 : 1
            Behavior on opacity { NumberAnimation { duration: 180 } }
            color: shellRoot.panelBlurEnabled ? Qt.rgba(0, 0, 0, 0.08) : shellRoot.panelSurfaceColor
            z: -1
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#66ffffff"
                shadowBlur: 0.65
                blurMax: 8
                shadowVerticalOffset: 0
                shadowHorizontalOffset: 0
            }
        }

        Rectangle {
            anchors.fill: trayIsland
            radius: trayIsland.radius
            color: shellRoot.panelBlurEnabled ? Qt.rgba(0, 0, 0, 0.08) : shellRoot.panelSurfaceColor
            visible: trayIsland.visible
            z: -1
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#66ffffff"
                shadowBlur: 0.65
                blurMax: 8
                shadowVerticalOffset: 0
                shadowHorizontalOffset: 0
            }
        }

        // Отдельный островок трея в правом углу экрана.
        Rectangle {
            id: trayIsland
            anchors { top: parent.top; topMargin: 10; right: parent.right; rightMargin: 16 }
            width: trayRow.implicitWidth + 34
            height: 32
            radius: 16
            color: shellRoot.panelSurfaceColor
            visible: trayRow.implicitWidth > 0
                && x >= Math.max(controlWidget.x + controlWidget.width,
                                 island.x + island.width) + 8
            onVisibleChanged: if (!visible) trayMenuPopup.visible = false

            Row {
                id: trayRow
                anchors { left: parent.left; leftMargin: 17; verticalCenter: parent.verticalCenter }
                spacing: 5

                Repeater {
                    model: SystemTray.items

                    delegate: Item {
                        id: trayIcon
                        required property var modelData
                        width: 19
                        height: 24

                        Image {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            source: parent.modelData.icon
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        MouseArea {
                            id: trayMouse
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                let item = parent.modelData
                                if (mouse.button === Qt.MiddleButton) {
                                    item.secondaryActivate()
                                } else if (mouse.button === Qt.RightButton || item.onlyMenu) {
                                    trayMenuPopup.openFor(item, trayIcon, mainWindow)
                                } else {
                                    item.activate()
                                }
                            }
                            onWheel: wheel => parent.modelData.scroll(wheel.angleDelta.y, false)
                        }
                    }
                }
            }

        }

        PlayerWidget {
            id: playerWidget
            visible: !mainWindow.recordingPanelVisible
            themeRoot: shellRoot
            hostWindow: mainWindow
            settingsPanel: controlCenter
            centerIsland: island
        }

        IslandWidget {
            id: island
            themeRoot: shellRoot
            menuOpen: shellRoot.menuOpen
            hostWindow: mainWindow
            settingsPanel: controlCenter
            mediaWidget: playerWidget
            systemData: sharedSystemData
        }

        ControlWidget {
            id: controlWidget
            visible: !mainWindow.recordingPanelVisible
            themeRoot: shellRoot
            hostWindow: mainWindow
            settingsPanel: controlCenter
            centerIsland: island
            mediaWidget: playerWidget
        }

        ControlCenter {
            id: controlCenter
            themeRoot: shellRoot
            hostWindow: mainWindow
            centerIsland: island
            controlButton: controlWidget
            systemData: sharedSystemData
        }


    }
    }
}
