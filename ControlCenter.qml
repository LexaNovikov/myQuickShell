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
    id: controlCenter
    property var themeRoot: null
    property var hostWindow: null
    property var centerIsland: null
    property var controlButton: null
    property var systemData: null
    readonly property bool wifiPowerHovered: wifiPowerHover.hovered
    property bool isOpen: false
    property bool wifiMenuOpen: false
    property bool bluetoothMenuOpen: false
    property bool nightModeMenuOpen: false
    property bool powerMenuOpen: false
    property bool personalizationMenuOpen: false
    property bool notificationMenuOpen: false
    readonly property int notificationMenuHeight: notificationHistory.preferredHeight + 32
    property int pointerHoldCount: 0
    property bool controlCloseSuppressed: false
    property bool wifiEnabled: false
    property bool wifiToggleBlocked: false
    readonly property bool wifiPowerReady: isOpen
        && controlButton.width >= 407
        && controlButton.height >= homeMenuHeight
        && !wifiToggleBlocked
    property string wifiDevice: "wlan0"
    property string wifiConnection: ""
    property string wifiSsid: ""
    property string wifiIp: "—"
    property int wifiSignal: 0
    property string wifiBand: "—"
    property string wifiLastConnection: ""
    property string wifiPendingSsid: ""
    property string wifiConnectingSsid: ""
    property string wifiActionMessage: ""
    property bool wifiPasswordPromptOpen: false
    property var wifiSavedNetworks: []
    property var wifiVisibleNetworks: []
    readonly property var wifiAvailableSavedNetworks: {
        let visible = ({})
        for (let i = 0; i < wifiVisibleNetworks.length; ++i)
            visible[wifiVisibleNetworks[i].ssid] = true

        let networks = []
        for (let j = 0; j < wifiSavedNetworks.length; ++j) {
            let saved = wifiSavedNetworks[j]
            if (visible[saved.name] || saved.name === wifiConnection || saved.name === wifiSsid)
                networks.push(saved)
        }
        return networks
    }
    readonly property int wifiSavedBlockHeight: Math.min(170, 43 + Math.max(1, wifiAvailableSavedNetworks.length) * 28)
    readonly property int wifiNewBlockHeight: Math.min(190, 43 + Math.max(1, wifiNewNetworks.length) * 28)
    readonly property int wifiMenuHeight: 32 + 52 + 8 + wifiSavedBlockHeight + 8 + wifiNewBlockHeight
    readonly property var wifiNewNetworks: {
        let saved = ({})
        for (let i = 0; i < wifiSavedNetworks.length; ++i)
            saved[wifiSavedNetworks[i].name] = true

        let networks = []
        for (let j = 0; j < wifiVisibleNetworks.length; ++j) {
            let network = wifiVisibleNetworks[j]
            if (!saved[network.ssid] && network.ssid !== wifiSsid)
                networks.push(network)
        }
        return networks
    }

    property bool bluetoothEnabled: false
    property string bluetoothCurrentAddress: ""
    property string bluetoothCurrentName: ""
    onWifiEnabledChanged: if (themeRoot && themeRoot.isPrimaryPanel(hostWindow)) themeRoot.wifiEnabled = wifiEnabled
    onWifiSsidChanged: if (themeRoot && themeRoot.isPrimaryPanel(hostWindow)) themeRoot.wifiSsid = wifiSsid
    onWifiConnectionChanged: if (themeRoot && themeRoot.isPrimaryPanel(hostWindow)) themeRoot.wifiConnection = wifiConnection
    onBluetoothEnabledChanged: if (themeRoot && themeRoot.isPrimaryPanel(hostWindow)) themeRoot.bluetoothEnabled = bluetoothEnabled
    onBluetoothCurrentNameChanged: if (themeRoot && themeRoot.isPrimaryPanel(hostWindow)) themeRoot.bluetoothCurrentName = bluetoothCurrentName

    function syncConnectivityFromRoot() {
        if (!themeRoot || themeRoot.isPrimaryPanel(hostWindow) || isOpen) return
        wifiEnabled = themeRoot.wifiEnabled
        wifiSsid = themeRoot.wifiSsid
        wifiConnection = themeRoot.wifiConnection
        bluetoothEnabled = themeRoot.bluetoothEnabled
        bluetoothCurrentName = themeRoot.bluetoothCurrentName
    }

    Connections {
        target: themeRoot
        function onWifiEnabledChanged() { controlCenter.syncConnectivityFromRoot() }
        function onWifiSsidChanged() { controlCenter.syncConnectivityFromRoot() }
        function onWifiConnectionChanged() { controlCenter.syncConnectivityFromRoot() }
        function onBluetoothEnabledChanged() { controlCenter.syncConnectivityFromRoot() }
        function onBluetoothCurrentNameChanged() { controlCenter.syncConnectivityFromRoot() }
    }
    property string bluetoothCurrentType: "Device"
    property int bluetoothCurrentBattery: -1
    property string bluetoothLastAddress: ""
    property string bluetoothPendingAddress: ""
    property string bluetoothActionMessage: ""
    property var bluetoothSavedDevices: []
    property var bluetoothVisibleDevices: []
    property var bluetoothConnectedAddresses: []
    readonly property var bluetoothNewDevices: {
        let saved = ({})
        for (let i = 0; i < bluetoothSavedDevices.length; ++i)
            saved[bluetoothSavedDevices[i].address] = true

        let devices = []
        for (let j = 0; j < bluetoothVisibleDevices.length; ++j) {
            let device = bluetoothVisibleDevices[j]
            if (!saved[device.address]) devices.push(device)
        }
        return devices
    }
    readonly property int bluetoothSavedBlockHeight: Math.min(170, 43 + Math.max(1, bluetoothSavedDevices.length) * 28)
    readonly property int bluetoothNewBlockHeight: Math.min(190, 43 + Math.max(1, bluetoothNewDevices.length) * 28)
    readonly property int bluetoothMenuHeight: 32 + 52 + 8 + bluetoothSavedBlockHeight + 8 + bluetoothNewBlockHeight
    readonly property int nightModeMenuHeight: 32 + nightModeMenu.implicitHeight
    readonly property int powerMenuHeight: 368
    readonly property int personalizationMenuHeight: 544 + (customAccentOpen ? 56 : 0)
        + (wallpaperDirectoryEditing ? wallpaperDirectoryEditor.implicitHeight + personalizationMenu.spacing : 0)
        + (fontPickerOpen ? fontPicker.implicitHeight + personalizationMenu.spacing : 0)
    readonly property var wallpapers: themeRoot.wallpapers
    readonly property string selectedWallpaper: themeRoot.selectedWallpaper
    property string customAccentText: themeRoot.accentColor
    property bool customAccentOpen: false
    property bool wallpaperDirectoryEditing: false
    property bool wallpaperDirectorySaving: false
    property bool fontPickerOpen: false
    property var availableFonts: []
    readonly property var matchingFonts: {
        const query = fontSearch.text.trim().toLowerCase()
        return availableFonts.filter(family => family.toLowerCase().includes(query))
    }
    onFontPickerOpenChanged: if (!fontPickerOpen) fontSearch.focus = false
    onWallpaperDirectoryEditingChanged: {
        if (!wallpaperDirectoryEditing) {
            wallpaperDirectorySaving = false
            wallpaperDirectoryField.focus = false
        }
    }
    onWallpapersChanged: {
        wallpaperSlide.stop()
        wallpaperCarousel.position = Math.max(0, wallpapers.indexOf(selectedWallpaper))
    }
    onSelectedWallpaperChanged: {
        const index = wallpapers.indexOf(selectedWallpaper)
        if (index < 0) return
        wallpaperSlide.stop()
        wallpaperSlide.from = wallpaperCarousel.position
        wallpaperSlide.to = wallpaperCarousel.position + wallpaperOffset(index, wallpaperCarousel.position)
        wallpaperSlide.start()
    }
    Connections {
        target: controlCenter.themeRoot
        function onWallpaperDirectoryChanged() {
            wallpaperDirectoryField.text = controlCenter.themeRoot.wallpaperDirectory
        }
        function onWallpaperCatalogFinished(success) {
            if (!controlCenter.wallpaperDirectorySaving) return
            controlCenter.wallpaperDirectorySaving = false
            if (success)
                controlCenter.wallpaperDirectoryEditing = false
            else
                wallpaperDirectoryField.forceActiveFocus(Qt.OtherFocusReason)
        }
    }
    readonly property var accentPalette: ["#25d8a3", "#e993dc", "#e2aa76", "#ed414b"]
    property bool nightModeForced: themeRoot.nightModeForced
    property bool nightModeScheduleEnabled: themeRoot.nightModeScheduleEnabled
    property bool nightModeActive: false
    property int nightModeTemperature: themeRoot.nightModeTemperature
    property string nightModeFrom: themeRoot.nightModeFrom
    property string nightModeTo: themeRoot.nightModeTo
    onNightModeForcedChanged: {
        if (themeRoot.nightModeForced !== nightModeForced)
            themeRoot.nightModeForced = nightModeForced
        refreshNightModeActive()
    }
    onNightModeScheduleEnabledChanged: {
        if (themeRoot.nightModeScheduleEnabled !== nightModeScheduleEnabled)
            themeRoot.nightModeScheduleEnabled = nightModeScheduleEnabled
        refreshNightModeActive()
    }
    onNightModeTemperatureChanged: {
        if (themeRoot.nightModeTemperature !== nightModeTemperature)
            themeRoot.nightModeTemperature = nightModeTemperature
    }
    onNightModeFromChanged: {
        if (themeRoot.nightModeFrom !== nightModeFrom)
            themeRoot.nightModeFrom = nightModeFrom
        refreshNightModeActive()
    }
    onNightModeToChanged: {
        if (themeRoot.nightModeTo !== nightModeTo)
            themeRoot.nightModeTo = nightModeTo
        refreshNightModeActive()
    }
    Connections {
        target: themeRoot
        function onNightModeForcedChanged() {
            if (controlCenter.nightModeForced !== themeRoot.nightModeForced)
                controlCenter.nightModeForced = themeRoot.nightModeForced
                controlCenter.restartNightMode()
        }
        function onNightModeScheduleEnabledChanged() {
            if (controlCenter.nightModeScheduleEnabled !== themeRoot.nightModeScheduleEnabled)
                controlCenter.nightModeScheduleEnabled = themeRoot.nightModeScheduleEnabled
                controlCenter.restartNightMode()
        }
        function onNightModeTemperatureChanged() {
            if (controlCenter.nightModeTemperature !== themeRoot.nightModeTemperature)
                controlCenter.nightModeTemperature = themeRoot.nightModeTemperature
                controlCenter.restartNightMode()
        }
        function onNightModeFromChanged() {
            if (controlCenter.nightModeFrom !== themeRoot.nightModeFrom)
                controlCenter.nightModeFrom = themeRoot.nightModeFrom
                controlCenter.restartNightMode()
        }
        function onNightModeToChanged() {
            if (controlCenter.nightModeTo !== themeRoot.nightModeTo)
                controlCenter.nightModeTo = themeRoot.nightModeTo
                controlCenter.restartNightMode()
        }
    }
    property string nightModeError: ""
    property bool nightModeApplyPending: false
    readonly property real memoryUsedGiB: systemData.memoryUsedGiB
    readonly property int processorUsage: systemData.processorUsage
    readonly property bool batteryPresent: systemData.batteryPresent
    readonly property int batteryPercent: systemData.batteryPercent
    property int lastDischargingBatteryPercent: -1
    readonly property string batteryStatus: systemData.batteryStatus
    readonly property int batteryMinutes: systemData.batteryMinutes
    readonly property int batteryHealth: systemData.batteryHealth
    readonly property string powerProfile: systemData.powerProfile
    property string audioStatusError: ""
    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property var audioSource: Pipewire.defaultAudioSource
    readonly property string audioOutputName: audioSink
        ? (audioSink.description || audioSink.nickname || audioSink.name || "No output")
        : "No output"
    readonly property int audioOutputVolume: audioSink && audioSink.audio
        ? Math.round(audioSink.audio.volume * 100)
        : 0
    readonly property string audioInputName: audioSource
        ? (audioSource.description || audioSource.nickname || audioSource.name || "No microphone")
        : "No microphone"
    readonly property int audioInputVolume: audioSource && audioSource.audio
        ? Math.round(audioSource.audio.volume * 100)
        : 0
    property var audioApps: []
    property var audioOutputs: []
    property var audioInputs: []
    property bool audioOutputMenuOpen: false
    property bool audioInputMenuOpen: false
    property bool audioAdjustmentActive: false
    readonly property int primaryFontSize: 16
    readonly property int secondaryFontSize: 13
    readonly property int smallFontSize: 11
    readonly property int wideTileWidth: 154
    readonly property int audioRowCount: Math.max(1, Math.min(3, audioApps.length))
    readonly property int audioBlockHeight: 154 + audioRowCount * 24
    readonly property int homeMenuHeight: 294 + audioBlockHeight

    function compactAudioDeviceName(value) {
        let name = (value || "").replace(/\s+/g, " ").trim()
        name = name.replace(/\s+(analog|digital|stereo|mono|аналоговый|аналоговое|цифровой|цифровое|стерео|моно).*$/i, "")
        if (name.length <= 20) return name
        return name.substring(0, 17).trim() + "..."
    }

    function wallpaperOffset(index, position) {
        let count = wallpapers.length
        if (count < 2) return index - position
        let offset = index - position
        while (offset > count / 2) offset -= count
        while (offset < -count / 2) offset += count
        return offset
    }

    function toggleCustomAccent() {
        customAccentOpen = !customAccentOpen
        if (customAccentOpen) {
            fontPickerOpen = false
            Qt.callLater(() => customAccentField.forceActiveFocus(Qt.MouseFocusReason))
        }
    }

    function setAccent(value) {
        const accent = value.trim()
        if (!themeRoot.validAccent(accent)) return

        themeRoot.accentColor = accent.toLowerCase()
        themeRoot.smartPaletteEnabled = false
        customAccentOpen = false
        customAccentText = themeRoot.accentColor
        themeRoot.savePersonalizationSettings()
    }

    function toggleSmartPalette() {
        themeRoot.smartPaletteEnabled = !themeRoot.smartPaletteEnabled
        themeRoot.savePersonalizationSettings()
        if (themeRoot.smartPaletteEnabled)
            themeRoot.updateAccentFromWallpaper(selectedWallpaper)
    }

    function toggleWallpaperDirectoryEditor() {
        wallpaperDirectoryEditing = !wallpaperDirectoryEditing
        if (wallpaperDirectoryEditing) {
            fontPickerOpen = false
            wallpaperDirectoryField.text = themeRoot.wallpaperDirectory
            Qt.callLater(() => {
                if (wallpaperDirectoryEditing)
                    wallpaperDirectoryField.forceActiveFocus(Qt.OtherFocusReason)
            })
        }
    }

    function saveWallpaperDirectory() {
        if (themeRoot.wallpaperCatalogBusy) return

        wallpaperDirectorySaving = true
        themeRoot.refreshWallpapers(wallpaperDirectoryField.text.trim())
    }

    function toggleFontPicker() {
        if (fontPickerOpen) {
            fontPickerOpen = false
            return
        }
        customAccentOpen = false
        wallpaperDirectoryEditing = false

        const defaultFamily = ShellTheme.defaultFontFamily
        const installed = Qt.fontFamilies().filter(family => family !== defaultFamily)
        installed.sort((a, b) => a.localeCompare(b))
        availableFonts = [defaultFamily, ...installed]
        fontSearch.clear()
        fontPickerOpen = true
        fontList.positionViewAtBeginning()
        fontList.currentIndex = 0
        Qt.callLater(() => {
            if (fontPickerOpen)
                fontSearch.forceActiveFocus(Qt.OtherFocusReason)
        })
    }

    function selectFont(family: string) {
        ShellTheme.fontFamily = family
        themeRoot.savePersonalizationSettings()
        fontPickerOpen = false
    }

    function openPersonalizationMenu() {
        closeAudioDeviceMenus()
        wifiMenuOpen = false
        bluetoothMenuOpen = false
        nightModeMenuOpen = false
        powerMenuOpen = false
        personalizationMenuOpen = true
        customAccentOpen = false
        wallpaperDirectoryEditing = false
        fontPickerOpen = false
        themeRoot.refreshWallpapers(themeRoot.wallpaperDirectory)
    }

    function splitNmcli(line) {
        let fields = []
        let field = ""
        let escaped = false

        for (let i = 0; i < line.length; ++i) {
            let character = line[i]
            if (escaped) {
                field += character
                escaped = false
            } else if (character === "\\") {
                escaped = true
            } else if (character === ":") {
                fields.push(field)
                field = ""
            } else {
                field += character
            }
        }
        fields.push(field)
        return fields
    }

    function bandFromFrequency(frequency) {
        let mhz = parseFloat(frequency)
        if (isNaN(mhz)) return "—"
        if (mhz >= 5925) return "6 GHz"
        if (mhz >= 4900) return "5 GHz"
        return "2.4 GHz"
    }

    function refreshWifi() {
        if (!wifiRadioQuery.running) wifiRadioQuery.running = true
        if (!wifiStatusQuery.running) wifiStatusQuery.running = true
        if (!wifiAccessPointsQuery.running) wifiAccessPointsQuery.running = true
        if (!wifiSavedQuery.running) wifiSavedQuery.running = true
        if (!wifiIpQuery.running) wifiIpQuery.running = true
    }

    function refreshConnectivitySummary() {
        if (!wifiRadioQuery.running) wifiRadioQuery.running = true
        if (!wifiStatusQuery.running) wifiStatusQuery.running = true
        if (!bluetoothPowerQuery.running) bluetoothPowerQuery.running = true
        if (!bluetoothConnectedQuery.running) bluetoothConnectedQuery.running = true
    }

    function closeAudioDeviceMenus() {
        audioOutputMenuOpen = false
        audioInputMenuOpen = false
    }

    function openWifiMenu() {
        closeAudioDeviceMenus()
        bluetoothMenuOpen = false
        nightModeMenuOpen = false
        powerMenuOpen = false
        personalizationMenuOpen = false
        wifiMenuOpen = true
        refreshWifi()
        if (wifiEnabled && !wifiRescanCommand.running)
            wifiRescanCommand.running = true
    }

    function holdPanelOpen(hold) {
        pointerHoldCount = Math.max(0, pointerHoldCount + (hold ? 1 : -1))
        if (pointerHoldCount > 0)
            controlButton.closeTimer.stop()
        else if (!controlButton.hoverHandler.hovered && !controlCloseSuppressed)
            controlButton.closeTimer.restart()
    }

    function toggleWifi() {
        if (wifiToggleBlocked || wifiRadioCommand.running) return

        if (wifiEnabled) {
            if (wifiConnection !== "") wifiLastConnection = wifiConnection
            wifiRadioCommand.reconnectAfterEnable = false
            wifiRadioCommand.command = ["nmcli", "radio", "wifi", "off"]
        } else {
            wifiRadioCommand.reconnectAfterEnable = true
            wifiRadioCommand.command = ["nmcli", "radio", "wifi", "on"]
        }
        wifiRadioCommand.running = true
    }

    function connectSavedNetwork(name) {
        if (name === "" || wifiConnectCommand.running) return
        wifiLastConnection = name
        wifiConnectingSsid = name
        wifiActionMessage = "Connecting…"

        if (!wifiEnabled) {
            if (wifiRadioCommand.running) return
            wifiRadioCommand.reconnectAfterEnable = true
            wifiRadioCommand.command = ["nmcli", "radio", "wifi", "on"]
            wifiRadioCommand.running = true
            return
        }

        wifiConnectCommand.command = ["nmcli", "--wait", "10", "connection", "up", "id", name]
        wifiConnectCommand.running = true
    }

    function savedNetworkIsActive(name) {
        return name === wifiConnection || name === wifiSsid
    }

    function activateSavedNetwork(name) {
        if (savedNetworkIsActive(name)) disconnectCurrentNetwork()
        else connectSavedNetwork(name)
    }

    function disconnectCurrentNetwork() {
        if (wifiConnectCommand.running || wifiDevice === "") return
        wifiConnectingSsid = ""
        wifiActionMessage = "Disconnecting…"
        wifiConnectCommand.command = ["nmcli", "device", "disconnect", wifiDevice]
        wifiConnectCommand.running = true
    }

    function requestVisibleNetwork(network) {
        let security = network.security.trim()
        if (security !== "" && security !== "--") {
            wifiPendingSsid = network.ssid
            wifiPasswordPromptOpen = true
            return
        }
        connectVisibleNetwork(network.ssid, "")
    }

    function connectVisibleNetwork(ssid, password) {
        if (ssid === "" || wifiConnectCommand.running) return
        let connectCommand = ["nmcli", "--wait", "15", "device", "wifi", "connect", ssid]
        if (password !== "") connectCommand.push("password", password)
        wifiConnectingSsid = ssid
        wifiActionMessage = "Connecting…"
        wifiConnectCommand.command = connectCommand
        wifiConnectCommand.running = true
        wifiPasswordPromptOpen = false
    }

    function parseBluetoothDevices(output) {
        let devices = []
        let seen = ({})
        let lines = output.trim().split("\n")
        for (let i = 0; i < lines.length; ++i) {
            let match = lines[i].match(/^Device\s+([0-9A-Fa-f:]{17})\s+(.+)$/)
            if (!match || seen[match[1]]) continue
            seen[match[1]] = true
            devices.push({ address: match[1], name: match[2].trim() })
        }
        return devices
    }

    function bluetoothIsConnected(address) {
        for (let i = 0; i < bluetoothConnectedAddresses.length; ++i) {
            if (bluetoothConnectedAddresses[i] === address) return true
        }
        return false
    }

    function refreshBluetooth() {
        if (!bluetoothPowerQuery.running) bluetoothPowerQuery.running = true
        if (!bluetoothSavedQuery.running) bluetoothSavedQuery.running = true
        if (!bluetoothConnectedQuery.running) bluetoothConnectedQuery.running = true
        if (!bluetoothDevicesQuery.running) bluetoothDevicesQuery.running = true
    }

    function openBluetoothMenu() {
        closeAudioDeviceMenus()
        wifiMenuOpen = false
        nightModeMenuOpen = false
        powerMenuOpen = false
        personalizationMenuOpen = false
        bluetoothMenuOpen = true
        refreshBluetooth()
        if (bluetoothEnabled && !bluetoothScanCommand.running)
            bluetoothScanCommand.running = true
    }

    function toggleBluetooth() {
        if (bluetoothPowerCommand.running) return
        if (bluetoothEnabled && bluetoothCurrentAddress !== "")
            bluetoothLastAddress = bluetoothCurrentAddress
        bluetoothPowerCommand.reconnectAfterEnable = !bluetoothEnabled
        bluetoothPowerCommand.command = ["bluetoothctl", "power", bluetoothEnabled ? "off" : "on"]
        bluetoothPowerCommand.running = true
    }

    function activateBluetoothDevice(device) {
        if (!device || device.address === "" || bluetoothDeviceCommand.running || bluetoothPairCommand.running) return
        bluetoothPendingAddress = device.address
        bluetoothActionMessage = bluetoothIsConnected(device.address) ? "Disconnecting…" : "Connecting…"
        bluetoothDeviceCommand.command = ["bluetoothctl", bluetoothIsConnected(device.address) ? "disconnect" : "connect", device.address]
        bluetoothDeviceCommand.running = true
    }

    function pairBluetoothDevice(device) {
        if (!device || device.address === "" || bluetoothPairCommand.running || bluetoothDeviceCommand.running) return
        bluetoothPendingAddress = device.address
        bluetoothActionMessage = "Pairing…"
        bluetoothPairCommand.command = ["bluetoothctl", "--agent", "NoInputNoOutput", "--timeout", "30", "pair", device.address]
        bluetoothPairCommand.running = true
    }

    function validNightTime(value) {
        let match = value.match(/^([01][0-9]|2[0-3]):([0-5][0-9]):([0-5][0-9])$/)
        return match !== null
    }

    function nightMinutes(value) {
        let parts = value.split(":")
        if (parts.length < 2) return 0
        return (parseInt(parts[0]) || 0) * 60 + (parseInt(parts[1]) || 0)
    }

    function refreshNightModeActive() {
        if (nightModeForced) {
            nightModeActive = true
            return
        }
        if (!nightModeScheduleEnabled) {
            nightModeActive = false
            return
        }

        let now = new Date()
        let current = now.getHours() * 60 + now.getMinutes()
        let from = nightMinutes(nightModeFrom)
        let to = nightMinutes(nightModeTo)
        nightModeActive = from <= to
            ? current >= from && current < to
            : current >= from || current < to
    }

    function saveNightModeSettings() {
        nightModeSettingsFile.setText(JSON.stringify({
            forced: nightModeForced,
            schedule: nightModeScheduleEnabled,
            temperature: nightModeTemperature,
            from: nightModeFrom,
            to: nightModeTo
        }, null, 2))
    }

    function loadNightModeSettings() {
        let contents = nightModeSettingsFile.text().trim()
        if (contents !== "") {
            try {
                let settings = JSON.parse(contents)
                nightModeForced = settings.forced === true
                nightModeScheduleEnabled = settings.schedule === true
                if (settings.temperature >= 3000 && settings.temperature <= 6500)
                    nightModeTemperature = Math.round(settings.temperature / 100) * 100
                if (validNightTime(settings.from || "")) nightModeFrom = settings.from
                if (validNightTime(settings.to || "")) nightModeTo = settings.to
            } catch (error) {
                nightModeError = "Could not read schedule"
            }
            refreshNightModeActive()
            restartNightMode()
            return
        }
        refreshNightModeActive()
    }

    function restartNightMode() {
        nightModeRestartDelay.restart()
        refreshNightModeActive()
    }

    function applyNightModeSettings() {
        if (!themeRoot.isPrimaryPanel(hostWindow)) return
        if (nightModeApplyProcess.running) {
            nightModeApplyPending = true
            return
        }
        nightModeError = ""
        nightModeApplyProcess.command = [
            Quickshell.shellPath("night-mode-helper.sh"),
            nightModeForced ? "true" : "false",
            nightModeScheduleEnabled ? "true" : "false",
            nightModeTemperature.toString(),
            nightModeFrom,
            nightModeTo,
            nightModeActive ? "true" : "false"
        ]
        nightModeApplyProcess.running = true
    }

    function setNightModeForced(enabled) {
        nightModeForced = enabled
        saveNightModeSettings()
        restartNightMode()
    }

    function setNightModeSchedule(enabled) {
        nightModeScheduleEnabled = enabled
        if (enabled) nightModeForced = false
        saveNightModeSettings()
        restartNightMode()
    }

    function openNightModeMenu() {
        closeAudioDeviceMenus()
        wifiMenuOpen = false
        bluetoothMenuOpen = false
        powerMenuOpen = false
        personalizationMenuOpen = false
        nightModeMenuOpen = true
    }

    function openPowerMenu() {
        closeAudioDeviceMenus()
        wifiMenuOpen = false
        bluetoothMenuOpen = false
        nightModeMenuOpen = false
        personalizationMenuOpen = false
        powerMenuOpen = true
        refreshSystemPanels()
    }

    function setPowerProfile(profile) {
        if (powerProfileCommand.running || profile === powerProfile) return
        powerProfileCommand.command = [
            "busctl", "--system", "set-property",
            "net.hadess.PowerProfiles", "/net/hadess/PowerProfiles",
            "net.hadess.PowerProfiles", "ActiveProfile", "s", profile
        ]
        powerProfileCommand.running = true
    }

    function batteryTimeText() {
        if (!batteryPresent) return "No battery detected"
        if (batteryStatus === "full") return "Fully charged"
        if (batteryMinutes < 0)
            return batteryStatus === "charging" ? "Charging" : "Running on battery"
        let hours = Math.floor(batteryMinutes / 60)
        let minutes = batteryMinutes % 60
        if (batteryStatus === "charging")
            return "Full charge after  " + hours + "H " + minutes + "M"
        if (batteryStatus === "discharging")
            return "Battery empty after  " + hours + "H " + minutes + "M"
        return "Running on battery"
    }

    function runSessionAction(action) {
        if (sessionActionCommand.running) return
        sessionActionCommand.command = [Quickshell.shellPath("session-action.sh"), action]
        sessionActionCommand.running = true
    }

    function refreshSystemPanels() {
        systemData.refreshStats()
        if (!audioStatusQuery.running && !audioAdjustmentActive) audioStatusQuery.running = true
    }

    function setAudioVolume(command) {
        audioSetCommand.running = false
        audioSetCommand.command = command
        audioSetCommand.running = true
        audioRefreshDelay.restart()
    }

    function keepOpenAfterAudioDeviceSelection() {
        controlCloseSuppressed = true
        controlButton.closeTimer.stop()
        audioDeviceSelectionRelease.restart()
    }

    function setAudioDevice(kind, deviceId) {
        if (audioDeviceCommand.running || !deviceId) return
        keepOpenAfterAudioDeviceSelection()
        closeAudioDeviceMenus()
        audioDeviceCommand.command = [
            Quickshell.shellPath("audio-status.pl"),
            kind === "output" ? "set-default-output" : "set-default-input",
            deviceId
        ]
        audioDeviceCommand.running = true
    }

    onIsOpenChanged: {
        if (isOpen) {
            refreshSystemPanels()
        } else {
            notificationMenuOpen = false
            syncConnectivityFromRoot()
            audioDeviceSelectionRelease.stop()
            controlCloseSuppressed = false
            closeAudioDeviceMenus()
        }
    }

    Process {
        id: wifiRadioQuery
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector {
            onStreamFinished: controlCenter.wifiEnabled = this.text.trim() === "enabled"
        }
    }

    Process {
        id: wifiStatusQuery
        command: ["nmcli", "-t", "--escape", "yes", "-f", "DEVICE,TYPE,STATE,CONNECTION", "device", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                let device = controlCenter.wifiDevice
                let connection = ""
                let lines = this.text.trim().split("\n")
                for (let i = 0; i < lines.length; ++i) {
                    let fields = controlCenter.splitNmcli(lines[i])
                    if (fields.length >= 4 && fields[1] === "wifi") {
                        device = fields[0]
                        if (fields[2] === "connected") connection = fields[3]
                        break
                    }
                }
                controlCenter.wifiDevice = device
                controlCenter.wifiConnection = connection
                if (connection !== "") controlCenter.wifiConnectingSsid = ""
            }
        }
    }

    Process {
        id: wifiAccessPointsQuery
        command: ["nmcli", "-t", "--escape", "yes", "-f", "IN-USE,SSID,SIGNAL,FREQ,SECURITY", "device", "wifi", "list", "--rescan", "no"]
        stdout: StdioCollector {
            onStreamFinished: {
                let networks = []
                let seen = ({})
                let activeSsid = ""
                let activeSignal = 0
                let activeBand = "—"
                let lines = this.text.trim().split("\n")

                for (let i = 0; i < lines.length; ++i) {
                    if (lines[i] === "") continue
                    let fields = controlCenter.splitNmcli(lines[i])
                    if (fields.length < 5 || fields[1] === "") continue

                    let network = {
                        ssid: fields[1],
                        signal: parseInt(fields[2]) || 0,
                        frequency: fields[3],
                        security: fields[4]
                    }

                    if (!seen[network.ssid]) {
                        seen[network.ssid] = true
                        networks.push(network)
                    }

                    if (fields[0] === "*") {
                        activeSsid = network.ssid
                        activeSignal = network.signal
                        activeBand = controlCenter.bandFromFrequency(network.frequency)
                    }
                }

                networks.sort((left, right) => right.signal - left.signal)
                controlCenter.wifiVisibleNetworks = networks
                controlCenter.wifiSsid = activeSsid
                controlCenter.wifiSignal = activeSignal
                controlCenter.wifiBand = activeBand
            }
        }
    }

    Process {
        id: wifiSavedQuery
        command: ["nmcli", "-t", "--escape", "yes", "-f", "NAME,TYPE,TIMESTAMP", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                let networks = []
                let lines = this.text.trim().split("\n")
                for (let i = 0; i < lines.length; ++i) {
                    let fields = controlCenter.splitNmcli(lines[i])
                    if (fields.length >= 3 && fields[1] === "802-11-wireless") {
                        networks.push({ name: fields[0], timestamp: parseInt(fields[2]) || 0 })
                    }
                }
                networks.sort((left, right) => right.timestamp - left.timestamp)
                controlCenter.wifiSavedNetworks = networks
                if (controlCenter.wifiLastConnection === "" && networks.length > 0)
                    controlCenter.wifiLastConnection = networks[0].name
            }
        }
    }

    Process {
        id: wifiIpQuery
        command: ["nmcli", "-g", "IP4.ADDRESS", "device", "show", controlCenter.wifiDevice]
        stdout: StdioCollector {
            onStreamFinished: {
                let address = this.text.trim().split("\n")[0]
                controlCenter.wifiIp = address ? address.split("/")[0] : "—"
            }
        }
    }

    Process {
        id: wifiRescanCommand
        command: ["nmcli", "device", "wifi", "rescan"]
        onRunningChanged: if (!running) wifiRefreshDelay.restart()
    }

    Process {
        id: wifiRadioCommand
        property bool reconnectAfterEnable: false
        onRunningChanged: {
            if (running) return
            if (reconnectAfterEnable && controlCenter.wifiLastConnection !== "") {
                reconnectAfterEnable = false
                wifiConnectCommand.command = ["nmcli", "--wait", "10", "connection", "up", "id", controlCenter.wifiLastConnection]
                wifiConnectCommand.running = true
            }
            wifiRefreshDelay.restart()
        }
    }

    Process {
        id: wifiConnectCommand
        stderr: StdioCollector {
            onStreamFinished: {
                let error = this.text.trim()
                if (error !== "") controlCenter.wifiActionMessage = error
            }
        }
        onRunningChanged: {
            if (running) return
            wifiRefreshDelay.restart()
            wifiActionClearDelay.restart()
        }
    }

    Timer {
        id: wifiRefreshDelay
        interval: 1000
        repeat: false
        onTriggered: controlCenter.refreshWifi()
    }

    Timer {
        id: wifiActionClearDelay
        interval: 3500
        repeat: false
        onTriggered: {
            controlCenter.wifiActionMessage = ""
            controlCenter.wifiConnectingSsid = ""
        }
    }

    Timer {
        interval: controlCenter.isOpen ? 5000 : 10000
        running: themeRoot.primaryPanel === hostWindow || controlCenter.isOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (controlCenter.wifiMenuOpen)
                controlCenter.refreshWifi()
            else if (controlCenter.bluetoothMenuOpen)
                controlCenter.refreshBluetooth()
            else
                controlCenter.refreshConnectivitySummary()
        }
    }

    Process {
        id: bluetoothPowerQuery
        command: ["bluetoothctl", "show"]
        stdout: StdioCollector {
            onStreamFinished: controlCenter.bluetoothEnabled = /Powered:\s+yes/.test(this.text)
        }
    }

    Process {
        id: bluetoothSavedQuery
        command: ["bluetoothctl", "devices", "Paired"]
        stdout: StdioCollector {
            onStreamFinished: controlCenter.bluetoothSavedDevices = controlCenter.parseBluetoothDevices(this.text)
        }
    }

    Process {
        id: bluetoothDevicesQuery
        command: ["bluetoothctl", "devices"]
        stdout: StdioCollector {
            onStreamFinished: controlCenter.bluetoothVisibleDevices = controlCenter.parseBluetoothDevices(this.text)
        }
    }

    Process {
        id: bluetoothConnectedQuery
        command: ["bluetoothctl", "devices", "Connected"]
        stdout: StdioCollector {
            onStreamFinished: {
                let devices = controlCenter.parseBluetoothDevices(this.text)
                let addresses = []
                for (let i = 0; i < devices.length; ++i) addresses.push(devices[i].address)
                controlCenter.bluetoothConnectedAddresses = addresses

                if (devices.length > 0) {
                    controlCenter.bluetoothCurrentAddress = devices[0].address
                    controlCenter.bluetoothCurrentName = devices[0].name
                    controlCenter.bluetoothLastAddress = devices[0].address
                    controlCenter.bluetoothPendingAddress = ""
                    bluetoothInfoQuery.command = ["bluetoothctl", "info", devices[0].address]
                    if (!bluetoothInfoQuery.running) bluetoothInfoQuery.running = true
                } else {
                    controlCenter.bluetoothCurrentAddress = ""
                    controlCenter.bluetoothCurrentName = ""
                    controlCenter.bluetoothCurrentType = "Device"
                    controlCenter.bluetoothCurrentBattery = -1
                }
            }
        }
    }

    Process {
        id: bluetoothInfoQuery
        stdout: StdioCollector {
            onStreamFinished: {
                let output = this.text
                let iconMatch = output.match(/Icon:\s+([^\n]+)/)
                let icon = iconMatch ? iconMatch[1].trim().toLowerCase() : ""
                if (icon.indexOf("audio") !== -1 || /Audio Sink|Headset|Headphones/i.test(output))
                    controlCenter.bluetoothCurrentType = "Sound device"
                else if (icon.indexOf("phone") !== -1)
                    controlCenter.bluetoothCurrentType = "Phone"
                else if (icon.indexOf("input") !== -1 || /Human Interface Device/i.test(output))
                    controlCenter.bluetoothCurrentType = "Input device"
                else
                    controlCenter.bluetoothCurrentType = "Device"

                let batteryMatch = output.match(/Battery Percentage:\s+(?:0x[0-9a-f]+\s+)?\(([0-9]+)\)/i)
                controlCenter.bluetoothCurrentBattery = batteryMatch ? parseInt(batteryMatch[1]) : -1
            }
        }
    }

    Process {
        id: bluetoothScanCommand
        command: ["bluetoothctl", "--timeout", "4", "scan", "on"]
        onRunningChanged: if (!running) bluetoothRefreshDelay.restart()
    }

    Process {
        id: bluetoothPowerCommand
        property bool reconnectAfterEnable: false
        stdout: StdioCollector {
            onStreamFinished: {
                let output = this.text.trim()
                if (/Failed|No default controller/i.test(output)) controlCenter.bluetoothActionMessage = output.split("\n").pop()
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                let error = this.text.trim()
                if (error !== "") controlCenter.bluetoothActionMessage = error
            }
        }
        onRunningChanged: {
            if (running) return
            if (reconnectAfterEnable && controlCenter.bluetoothLastAddress !== "") {
                reconnectAfterEnable = false
                controlCenter.bluetoothPendingAddress = controlCenter.bluetoothLastAddress
                controlCenter.bluetoothActionMessage = "Connecting…"
                bluetoothDeviceCommand.command = ["bluetoothctl", "connect", controlCenter.bluetoothLastAddress]
                bluetoothDeviceCommand.running = true
            }
            bluetoothRefreshDelay.restart()
            bluetoothActionClearDelay.restart()
        }
    }

    Process {
        id: bluetoothDeviceCommand
        stdout: StdioCollector {
            onStreamFinished: {
                let output = this.text.trim()
                if (/Failed|not available|No default controller/i.test(output)) controlCenter.bluetoothActionMessage = output.split("\n").pop()
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                let error = this.text.trim()
                if (error !== "") controlCenter.bluetoothActionMessage = error
            }
        }
        onRunningChanged: {
            if (running) return
            bluetoothRefreshDelay.restart()
            bluetoothActionClearDelay.restart()
        }
    }

    Process {
        id: bluetoothPairCommand
        stdout: StdioCollector {
            onStreamFinished: {
                let output = this.text.trim()
                if (/Failed|Authentication|not available|No default controller/i.test(output)) controlCenter.bluetoothActionMessage = output.split("\n").pop()
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                let error = this.text.trim()
                if (error !== "") controlCenter.bluetoothActionMessage = error
            }
        }
        onRunningChanged: {
            if (running || controlCenter.bluetoothPendingAddress === "") return
            bluetoothTrustCommand.command = ["bluetoothctl", "trust", controlCenter.bluetoothPendingAddress]
            bluetoothTrustCommand.running = true
        }
    }

    Process {
        id: bluetoothTrustCommand
        onRunningChanged: {
            if (running || controlCenter.bluetoothPendingAddress === "") return
            controlCenter.bluetoothActionMessage = "Connecting…"
            bluetoothDeviceCommand.command = ["bluetoothctl", "connect", controlCenter.bluetoothPendingAddress]
            bluetoothDeviceCommand.running = true
        }
    }

    Timer {
        id: bluetoothRefreshDelay
        interval: 900
        repeat: false
        onTriggered: controlCenter.refreshBluetooth()
    }

    Timer {
        id: bluetoothActionClearDelay
        interval: 4000
        repeat: false
        onTriggered: {
            controlCenter.bluetoothActionMessage = ""
            controlCenter.bluetoothPendingAddress = ""
        }
    }

    Timer {
        interval: 12000
        running: controlCenter.bluetoothMenuOpen && controlCenter.bluetoothEnabled
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!bluetoothScanCommand.running) bluetoothScanCommand.running = true
    }

    Timer {
        interval: 700
        running: true
        onTriggered: {
            const path = controlCenter.selectedWallpaper
            const screen = controlCenter.hostWindow.modelData
            if (path === "" || !screen) return

            wallpaperRestoreCommand.command = [
                Quickshell.shellPath("wallpaper-helper.sh"), "set",
                path, screen.name, path.slice(0, path.lastIndexOf("/") + 1)
            ]
            wallpaperRestoreCommand.running = true
        }
    }

    Process { id: wallpaperRestoreCommand }

    FileView {
        id: nightModeSettingsFile
        path: Quickshell.shellPath("night-mode.json")
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }

    Process {
        id: nightModeApplyProcess
        stderr: StdioCollector {
            onStreamFinished: {
                let error = this.text.trim()
                if (error !== "") controlCenter.nightModeError = error.split("\n").pop()
            }
        }
        onRunningChanged: {
            if (running || !controlCenter.nightModeApplyPending) return
            controlCenter.nightModeApplyPending = false
            nightModeRestartDelay.restart()
        }
    }

    Process { id: sessionActionCommand }

    Process {
        id: powerProfileCommand
        stderr: StdioCollector {
            onStreamFinished: {
                let error = this.text.trim()
                if (error !== "") console.warn("Could not change power profile:", error)
            }
        }
        onRunningChanged: {
            if (!running) systemData.refreshStats()
        }
    }

    Process {
        id: audioStatusQuery
        command: [Quickshell.shellPath("audio-status.pl")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let status = JSON.parse(this.text.trim())
                    controlCenter.audioOutputs = status.outputs || []
                    controlCenter.audioInputs = status.inputs || []
                    if (!controlCenter.audioAdjustmentActive)
                        controlCenter.audioApps = status.apps || []
                    controlCenter.audioStatusError = ""
                } catch (error) {
                    controlCenter.audioStatusError = "Audio data unavailable"
                }
            }
        }
    }

    Process { id: audioSetCommand }

    Process {
        id: audioDeviceCommand
        stderr: StdioCollector {
            onStreamFinished: {
                let error = this.text.trim()
                if (error !== "") console.warn("Could not change audio device:", error)
            }
        }
        onRunningChanged: {
            if (!running && !audioStatusQuery.running)
                audioStatusQuery.running = true
        }
    }

    Timer {
        interval: 2000
        running: controlCenter.isOpen
            && !controlCenter.wifiMenuOpen
            && !controlCenter.bluetoothMenuOpen
            && !controlCenter.nightModeMenuOpen
            && !controlCenter.personalizationMenuOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: controlCenter.refreshSystemPanels()
    }

    Timer {
        id: audioRefreshDelay
        interval: 250
        repeat: false
        onTriggered: {
            controlCenter.audioAdjustmentActive = false
            if (!audioStatusQuery.running) audioStatusQuery.running = true
        }
    }

    Timer {
        id: audioDeviceSelectionRelease
        interval: 400
        repeat: false
        onTriggered: {
            controlCenter.controlCloseSuppressed = false
            if (!controlButton.hoverHandler.hovered && controlCenter.pointerHoldCount === 0)
                controlButton.closeTimer.restart()
        }
    }

    Timer {
        id: nightModeRestartDelay
        interval: 120
        repeat: false
        onTriggered: controlCenter.applyNightModeSettings()
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const wasActive = controlCenter.nightModeActive
            controlCenter.refreshNightModeActive()
            if (wasActive !== controlCenter.nightModeActive)
                controlCenter.restartNightMode()
        }
    }

    Component.onCompleted: {
        loadNightModeSettings()
        syncConnectivityFromRoot()
    }

    anchors.fill: controlButton
    opacity: isOpen ? 1 : 0
    color: "transparent"
    clip: true

    HoverHandler {
        enabled: controlCenter.isOpen
        cursorShape: Qt.ArrowCursor
        onHoveredChanged: controlCenter.holdPanelOpen(hovered)
        Component.onDestruction: {
            if (hovered) controlCenter.holdPanelOpen(false)
        }
    }

    Behavior on opacity { NumberAnimation { duration: 180 } }

    Column {
        id: settingsHome
        anchors.fill: parent; anchors.margins: 16; spacing: 8
        visible: !controlCenter.wifiMenuOpen
            && !controlCenter.bluetoothMenuOpen
            && !controlCenter.nightModeMenuOpen
            && !controlCenter.powerMenuOpen
            && !controlCenter.personalizationMenuOpen
            && !controlCenter.notificationMenuOpen

        // --- РЯД 1: Wi-Fi, Night mode ---
        Row {
            spacing: 8
            Rectangle {
                id: wifiTile
                width: controlCenter.wideTileWidth; height: 52; radius: 24; color: themeRoot.panelCardColor
                Row {
                    anchors.fill: parent; anchors.margins: 6; spacing: 8
                    Rectangle {
                        width: 40; height: 40; radius: 20
                        color: controlCenter.wifiEnabled ? themeRoot.accentColor : "#262626"
                        Behavior on color { ColorAnimation { duration: 180 } }
                        HoverHandler {
                            id: wifiPowerHover
                            onHoveredChanged: {
                                if (!hovered && !controlButton.wifiToggleReadyTimer.running)
                                    controlCenter.wifiToggleBlocked = false
                            }
                        }
                        Image {
                            anchors.centerIn: parent
                            width: 21; height: 16
                            source: Quickshell.shellPath(controlCenter.wifiEnabled
                                ? "assets/wifi-glyph-on.png" : "assets/wifi-glyph-off.png")
                            sourceSize.width: 21; sourceSize.height: 16
                            smooth: true
                        }
                        MouseArea {
                            cursorShape: Qt.PointingHandCursor
                            anchors.fill: parent
                            enabled: controlCenter.wifiPowerReady
                            property bool pressStartedReady: false
                            onPressed: pressStartedReady = controlCenter.wifiPowerReady
                            onCanceled: pressStartedReady = false
                            onClicked: {
                                if (pressStartedReady && controlCenter.wifiPowerReady)
                                    controlCenter.toggleWifi()
                                pressStartedReady = false
                            }
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "Wi-Fi"; color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize }
                        Text {
                            width: 94
                            text: controlCenter.wifiEnabled
                                ? (controlCenter.wifiSsid || controlCenter.wifiConnection || "Not connected")
                                : "Off"
                            color: "#888888"; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                            elide: Text.ElideRight
                        }
                    }
                }
                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors { top: parent.top; right: parent.right; bottom: parent.bottom }
                    width: parent.width - 52
                    onClicked: controlCenter.openWifiMenu()
                }
            }
            Rectangle {
                id: nightModeTile
                width: controlCenter.wideTileWidth; height: 52; radius: 24; color: themeRoot.panelCardColor
                Row {
                    anchors.fill: parent; anchors.margins: 6; spacing: 8
                    Rectangle {
                        width: 40; height: 40; radius: 20
                        color: controlCenter.nightModeActive ? themeRoot.accentColor : "#262626"
                        Behavior on color { ColorAnimation { duration: 180 } }
                        Canvas {
                            anchors.centerIn: parent
                            width: 22; height: 22
                            property bool activeState: controlCenter.nightModeActive
                            property string accentColor: themeRoot.accentColor
                            onActiveStateChanged: requestPaint()
                            onAccentColorChanged: requestPaint()
                            onPaint: {
                                let ctx = getContext("2d")
                                ctx.reset()
                                ctx.fillStyle = activeState ? "#050505" : "#888888"
                                ctx.beginPath()
                                ctx.arc(10, 11, 7, 0, Math.PI * 2)
                                ctx.fill()
                                ctx.fillStyle = activeState ? accentColor : "#262626"
                                ctx.beginPath()
                                ctx.arc(13.5, 8.5, 7, 0, Math.PI * 2)
                                ctx.fill()
                            }
                        }
                        MouseArea {
                            cursorShape: Qt.PointingHandCursor
                            anchors.fill: parent
                            onClicked: controlCenter.setNightModeForced(!controlCenter.nightModeForced)
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "Night mode"; color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize }
                        Text {
                            text: controlCenter.nightModeForced
                                ? "On"
                                : (controlCenter.nightModeScheduleEnabled ? "Scheduled" : "Off")
                            color: "#888888"; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                        }
                    }
                }
                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors { top: parent.top; right: parent.right; bottom: parent.bottom }
                    width: parent.width - 52
                    onClicked: controlCenter.openNightModeMenu()
                }
            }
            Rectangle {
                width: 52; height: 52; radius: 26
                color: themeRoot.notificationSoundEnabled ? themeRoot.accentColor : themeRoot.panelCardColor
                Behavior on color { ColorAnimation { duration: 160 } }

                Canvas {
                    anchors.centerIn: parent
                    width: 22; height: 22
                    property bool soundEnabled: themeRoot.notificationSoundEnabled
                    onSoundEnabledChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d")
                        ctx.reset()
                        ctx.clearRect(0, 0, width, height)
                        ctx.strokeStyle = soundEnabled ? "#050505" : "#ffffff"
                        ctx.fillStyle = soundEnabled ? "#050505" : "#ffffff"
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
                        if (!soundEnabled) {
                            ctx.strokeStyle = "#ed414b"
                            ctx.lineWidth = 2.4
                            ctx.beginPath()
                            ctx.moveTo(3, 19)
                            ctx.lineTo(19, 3)
                            ctx.stroke()
                        }
                    }
                }

                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    onClicked: {
                        themeRoot.notificationSoundEnabled = !themeRoot.notificationSoundEnabled
                        themeRoot.saveNotificationSettings()
                    }
                }
            }
        }

        // --- РЯД 2: Bluetooth, Usage ---
        Row {
            spacing: 8
            Rectangle {
                id: bluetoothTile
                width: controlCenter.wideTileWidth; height: 52; radius: 24; color: themeRoot.panelCardColor
                Row {
                    anchors.fill: parent; anchors.margins: 6; spacing: 8
                    Rectangle {
                        width: 40; height: 40; radius: 20
                        color: controlCenter.bluetoothEnabled ? themeRoot.accentColor : "#262626"
                        Behavior on color { ColorAnimation { duration: 180 } }
                        Canvas {
                            anchors.centerIn: parent
                            width: 22; height: 22
                            property bool enabledState: controlCenter.bluetoothEnabled
                            onEnabledStateChanged: requestPaint()
                            onPaint: {
                                let ctx = getContext("2d")
                                ctx.reset()
                                ctx.strokeStyle = enabledState ? "#050505" : "#888888"
                                ctx.lineWidth = 2.2
                                ctx.lineCap = "round"
                                ctx.lineJoin = "round"
                                ctx.beginPath()
                                ctx.moveTo(10, 2)
                                ctx.lineTo(10, 20)
                                ctx.moveTo(10, 2)
                                ctx.lineTo(16, 7)
                                ctx.lineTo(5, 15)
                                ctx.moveTo(10, 20)
                                ctx.lineTo(16, 15)
                                ctx.lineTo(5, 7)
                                ctx.stroke()
                            }
                        }
                        MouseArea {
                            cursorShape: Qt.PointingHandCursor
                            anchors.fill: parent
                            onClicked: controlCenter.toggleBluetooth()
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "Bluetooth"; color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize }
                        Text {
                            width: 94
                            text: controlCenter.bluetoothEnabled
                                ? (controlCenter.bluetoothCurrentName || "Not connected")
                                : "Off"
                            color: "#888888"; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                            elide: Text.ElideRight
                        }
                    }
                }
                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors { top: parent.top; right: parent.right; bottom: parent.bottom }
                    width: parent.width - 52
                    onClicked: controlCenter.openBluetoothMenu()
                }
            }
            Rectangle {
                id: usageTile
                width: controlCenter.wideTileWidth; height: 52; radius: 24; color: themeRoot.panelCardColor
                Row {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    spacing: 1
                    visible: systemData.systemStatsError === ""

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: (parent.width - 2) / 3; spacing: 0
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Mem"; color: "#ffffff"
                            font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: controlCenter.memoryUsedGiB.toFixed(1) + " Gib"
                            color: "#e8d79a"
                            font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: (parent.width - 2) / 3; spacing: 0
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Proc"; color: "#ffffff"
                            font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: controlCenter.processorUsage
                            color: controlCenter.processorUsage >= 85
                                ? "#ff3048"
                                : (controlCenter.processorUsage >= 60 ? "#f0c45e" : themeRoot.accentColor)
                            font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: (parent.width - 2) / 3; spacing: 0
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Bat"; color: "#ffffff"
                            font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: controlCenter.batteryPresent ? controlCenter.batteryPercent : "—"
                            color: "#ffffff"
                            font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: systemData.systemStatsError !== ""
                    text: "Data unavailable"
                    color: "#f0c45e"
                    font.family: ShellTheme.fontFamily; font.pixelSize: 12
                }

                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    onClicked: controlCenter.openPowerMenu()
                }
            }
            Rectangle {
                width: 52; height: 52; radius: 26; color: themeRoot.panelCardColor

                Canvas {
                    anchors.centerIn: parent
                    width: 22; height: 22
                    onPaint: {
                        let ctx = getContext("2d")
                        ctx.reset()
                        ctx.fillStyle = "#ffffff"
                        ctx.beginPath()
                        ctx.arc(10, 11, 8, 0, Math.PI * 2)
                        ctx.fill()
                        ctx.fillStyle = "#161616"
                        ctx.beginPath()
                        ctx.arc(14, 7.5, 8, 0, Math.PI * 2)
                        ctx.fill()
                    }
                }

                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    onClicked: controlCenter.runSessionAction("lock-and-suspend")
                }
            }
        }

        Row {
            spacing: 8

            Rectangle {
                width: 184; height: 52; radius: 24
                color: themeRoot.panelCardColor
                Row {
                    anchors.fill: parent; anchors.margins: 6; spacing: 8
                    Rectangle {
                        width: 40; height: 40; radius: 20
                        color: "#262626"
                        Canvas {
                            anchors.centerIn: parent
                            width: 22; height: 22
                            onPaint: {
                                let ctx = getContext("2d")
                                ctx.reset()
                                ctx.strokeStyle = "#ffffff"
                                ctx.fillStyle = "#ffffff"
                                ctx.lineWidth = 3
                                ctx.lineCap = "round"
                                ctx.beginPath()
                                ctx.moveTo(18, 3)
                                ctx.lineTo(9, 12)
                                ctx.stroke()
                                ctx.beginPath()
                                ctx.moveTo(10, 11)
                                ctx.quadraticCurveTo(12, 14, 10, 17)
                                ctx.quadraticCurveTo(7, 20, 3, 18)
                                ctx.quadraticCurveTo(6, 16, 6, 14)
                                ctx.quadraticCurveTo(7, 11, 10, 11)
                                ctx.fill()
                            }
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            text: "Оформление"
                            color: "#ffffff"
                            font.family: ShellTheme.fontFamily; font.bold: true
                            font.pixelSize: controlCenter.primaryFontSize
                        }
                        Text {
                            text: "Цвет и обои"
                            color: "#888888"
                            font.family: ShellTheme.fontFamily
                            font.pixelSize: controlCenter.secondaryFontSize
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: controlCenter.openPersonalizationMenu()
                }
            }

            Rectangle {
                width: 184; height: 52; radius: 24
                color: themeRoot.panelCardColor
                Text {
                    anchors.centerIn: parent
                    text: "Уведомления · " + themeRoot.notificationHistory.length
                    color: "#ffffff"
                    font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 14
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        controlCenter.closeAudioDeviceMenus()
                        controlCenter.notificationMenuOpen = true
                    }
                }
            }
        }

        // --- ПОЛЗУНОК ЗВУКА ---
        Rectangle {
            id: audioBlock
            width: parent.width; height: controlCenter.audioBlockHeight; radius: 24; color: themeRoot.panelCardColor
            z: controlCenter.audioOutputMenuOpen || controlCenter.audioInputMenuOpen ? 10 : 0
            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            HoverHandler {
                cursorShape: Qt.ArrowCursor
                onHoveredChanged: controlCenter.holdPanelOpen(hovered)
                Component.onDestruction: {
                    if (hovered) controlCenter.holdPanelOpen(false)
                }
            }

            Text {
                anchors { top: parent.top; left: parent.left; topMargin: 12; leftMargin: 16 }
                width: 96
                text: controlCenter.audioStatusError === "" ? "Sound" : "Sound · offline"
                color: controlCenter.audioStatusError === "" ? "#ffffff" : "#f0c45e"
                font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
            }
            Item {
                id: outputDeviceSelector
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14; leftMargin: 120; rightMargin: 66 }
                height: 18

                Text {
                    id: outputDeviceName
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    width: Math.min(implicitWidth, parent.width - 17)
                    text: controlCenter.compactAudioDeviceName(controlCenter.audioOutputName)
                    color: "#777777"; elide: Text.ElideRight
                    font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                    maximumLineCount: 1
                }

                Canvas {
                    anchors { left: outputDeviceName.right; verticalCenter: parent.verticalCenter; leftMargin: 5 }
                    width: 10; height: 6
                    property bool expanded: controlCenter.audioOutputMenuOpen
                    onExpandedChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d")
                        ctx.reset()
                        ctx.strokeStyle = "#777777"
                        ctx.lineWidth = 1.5
                        ctx.lineCap = "round"
                        ctx.lineJoin = "round"
                        ctx.beginPath()
                        if (expanded) {
                            ctx.moveTo(1, 5)
                            ctx.lineTo(5, 1)
                            ctx.lineTo(9, 5)
                        } else {
                            ctx.moveTo(1, 1)
                            ctx.lineTo(5, 5)
                            ctx.lineTo(9, 1)
                        }
                        ctx.stroke()
                    }
                }

                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    id: outputDeviceSelectorMouse
                    anchors.fill: parent
                    property bool keepsPanelOpen: containsMouse || pressed
                    hoverEnabled: true
                    onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                    Component.onDestruction: {
                        if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                    }
                    onClicked: {
                        controlCenter.audioInputMenuOpen = false
                        controlCenter.audioOutputMenuOpen = controlCenter.audioOutputs.length > 0
                            && !controlCenter.audioOutputMenuOpen
                    }
                }
            }
            Text {
                anchors { top: parent.top; right: parent.right; topMargin: 14; rightMargin: 16 }
                width: 42
                horizontalAlignment: Text.AlignRight
                text: controlCenter.audioOutputVolume + "%"
                color: "#777777"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }

            Slider {
                id: outputVolumeSlider
                property bool keepsPanelOpen: hovered || pressed
                hoverEnabled: true
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 34; leftMargin: 14; rightMargin: 14 }
                height: 22; from: 0.0; to: 1.0; value: 0
                onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                Component.onDestruction: {
                    if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                }

                Binding {
                    target: outputVolumeSlider
                    property: "value"
                    value: controlCenter.audioSink && controlCenter.audioSink.audio
                        ? controlCenter.audioSink.audio.volume
                        : 0
                    when: !outputVolumeSlider.pressed
                    restoreMode: Binding.RestoreNone
                }

                background: Rectangle {
                    x: outputVolumeSlider.leftPadding
                    y: outputVolumeSlider.topPadding + (outputVolumeSlider.availableHeight - height) / 2
                    width: outputVolumeSlider.availableWidth; height: 22; radius: 11; color: themeRoot.panelTrackColor; clip: true
                    Rectangle {
                        width: outputVolumeSlider.visualPosition * (outputVolumeSlider.availableWidth - outputVolumeSlider.handle.width)
                               + outputVolumeSlider.handle.width / 2
                        height: parent.height
                        radius: 0
                        topLeftRadius: parent.radius
                        bottomLeftRadius: parent.radius
                        color: themeRoot.accentColor
                    }
                }
                handle: Rectangle {
                    x: outputVolumeSlider.leftPadding + outputVolumeSlider.visualPosition * (outputVolumeSlider.availableWidth - width)
                    y: outputVolumeSlider.topPadding + (outputVolumeSlider.availableHeight - height) / 2
                    width: 22; height: 22; radius: 11; color: "#ffffff"
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
                onPressedChanged: controlCenter.audioAdjustmentActive = pressed
                onMoved: {
                    if (controlCenter.audioSink && controlCenter.audioSink.audio)
                        controlCenter.audioSink.audio.volume = value
                }
            }

            Text {
                anchors { top: parent.top; left: parent.left; topMargin: 70; leftMargin: 16 }
                width: 96
                text: "Microphone"; color: "#ffffff"
                font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
            }
            Item {
                id: inputDeviceSelector
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 72; leftMargin: 120; rightMargin: 66 }
                height: 18

                Text {
                    id: inputDeviceName
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    width: Math.min(implicitWidth, parent.width - 17)
                    text: controlCenter.compactAudioDeviceName(controlCenter.audioInputName)
                    color: "#777777"; elide: Text.ElideRight
                    font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                    maximumLineCount: 1
                }

                Canvas {
                    anchors { left: inputDeviceName.right; verticalCenter: parent.verticalCenter; leftMargin: 5 }
                    width: 10; height: 6
                    property bool expanded: controlCenter.audioInputMenuOpen
                    onExpandedChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d")
                        ctx.reset()
                        ctx.strokeStyle = "#777777"
                        ctx.lineWidth = 1.5
                        ctx.lineCap = "round"
                        ctx.lineJoin = "round"
                        ctx.beginPath()
                        if (expanded) {
                            ctx.moveTo(1, 5)
                            ctx.lineTo(5, 1)
                            ctx.lineTo(9, 5)
                        } else {
                            ctx.moveTo(1, 1)
                            ctx.lineTo(5, 5)
                            ctx.lineTo(9, 1)
                        }
                        ctx.stroke()
                    }
                }

                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    id: inputDeviceSelectorMouse
                    anchors.fill: parent
                    property bool keepsPanelOpen: containsMouse || pressed
                    hoverEnabled: true
                    onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                    Component.onDestruction: {
                        if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                    }
                    onClicked: {
                        controlCenter.audioOutputMenuOpen = false
                        controlCenter.audioInputMenuOpen = controlCenter.audioInputs.length > 0
                            && !controlCenter.audioInputMenuOpen
                    }
                }
            }
            Text {
                anchors { top: parent.top; right: parent.right; topMargin: 72; rightMargin: 16 }
                width: 42
                horizontalAlignment: Text.AlignRight
                text: controlCenter.audioInputVolume + "%"
                color: "#777777"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }

            Slider {
                id: inputVolumeSlider
                property bool keepsPanelOpen: hovered || pressed
                hoverEnabled: true
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 92; leftMargin: 14; rightMargin: 14 }
                height: 22; from: 0.0; to: 1.0; value: 0
                onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                Component.onDestruction: {
                    if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                }

                Binding {
                    target: inputVolumeSlider
                    property: "value"
                    value: controlCenter.audioSource && controlCenter.audioSource.audio
                        ? controlCenter.audioSource.audio.volume
                        : 0
                    when: !inputVolumeSlider.pressed
                    restoreMode: Binding.RestoreNone
                }

                background: Rectangle {
                    x: inputVolumeSlider.leftPadding
                    y: inputVolumeSlider.topPadding + (inputVolumeSlider.availableHeight - height) / 2
                    width: inputVolumeSlider.availableWidth; height: 22; radius: 11; color: themeRoot.panelTrackColor; clip: true
                    Rectangle {
                        width: inputVolumeSlider.visualPosition * (inputVolumeSlider.availableWidth - inputVolumeSlider.handle.width)
                               + inputVolumeSlider.handle.width / 2
                        height: parent.height
                        radius: 0
                        topLeftRadius: parent.radius
                        bottomLeftRadius: parent.radius
                        color: themeRoot.accentColor
                    }
                }
                handle: Rectangle {
                    x: inputVolumeSlider.leftPadding + inputVolumeSlider.visualPosition * (inputVolumeSlider.availableWidth - width)
                    y: inputVolumeSlider.topPadding + (inputVolumeSlider.availableHeight - height) / 2
                    width: 22; height: 22; radius: 11; color: "#ffffff"
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
                onPressedChanged: controlCenter.audioAdjustmentActive = pressed
                onMoved: {
                    if (controlCenter.audioSource && controlCenter.audioSource.audio)
                        controlCenter.audioSource.audio.volume = value
                }
            }

            Text {
                anchors { top: parent.top; left: parent.left; topMargin: 128; leftMargin: 16 }
                text: "Apps"; color: "#ffffff"
                font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
            }

            Column {
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 150; leftMargin: 16; rightMargin: 14 }
                spacing: 2

                Repeater {
                    model: controlCenter.audioApps
                    Item {
                        id: audioAppRow
                        required property var modelData
                        width: parent.width; height: 22

                        Text {
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            width: 120
                            text: audioAppRow.modelData.name
                            color: "#d0d0d0"; elide: Text.ElideRight
                            font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                        }
                        Slider {
                            id: appVolumeSlider
                            property bool keepsPanelOpen: hovered || pressed
                            hoverEnabled: true
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 128 }
                            height: 12; from: 0.0; to: 1.0
                            value: Math.min(1, audioAppRow.modelData.volume / 100)
                            onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                            Component.onDestruction: {
                                if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                            }

                            background: Rectangle {
                                x: appVolumeSlider.leftPadding
                                y: appVolumeSlider.topPadding + (appVolumeSlider.availableHeight - height) / 2
                                width: appVolumeSlider.availableWidth; height: 10; radius: 5; color: themeRoot.panelTrackColor; clip: true
                                Rectangle {
                                    width: appVolumeSlider.visualPosition * (appVolumeSlider.availableWidth - appVolumeSlider.handle.width)
                                           + appVolumeSlider.handle.width / 2
                                    height: parent.height
                                    radius: 0
                                    topLeftRadius: parent.radius
                                    bottomLeftRadius: parent.radius
                                    color: themeRoot.accentColor
                                }
                            }
                            handle: Rectangle {
                                x: appVolumeSlider.leftPadding + appVolumeSlider.visualPosition * (appVolumeSlider.availableWidth - width)
                                y: appVolumeSlider.topPadding + (appVolumeSlider.availableHeight - height) / 2
                                width: 10; height: 10; radius: 5; color: "#ffffff"
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                            }
                            onPressedChanged: controlCenter.audioAdjustmentActive = pressed
                            onMoved: {
                                let percent = Math.round(value * 100)
                                controlCenter.setAudioVolume(["pactl", "set-sink-input-volume", audioAppRow.modelData.id.toString(), percent + "%"])
                            }
                        }
                    }
                }
            }

            Text {
                anchors { top: parent.top; left: parent.left; topMargin: 153; leftMargin: 16 }
                visible: controlCenter.audioApps.length === 0
                text: "No active apps"
                color: "#666666"; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }

            Rectangle {
                id: outputDeviceMenu
                x: 112; y: 32
                width: 206
                height: Math.min(4, controlCenter.audioOutputs.length) * 30 + 8
                radius: 18
                color: themeRoot.panelPopupColor
                border.color: "#202020"
                border.width: 1
                clip: true
                z: 30
                property bool keepsPanelOpen: enabled && outputDeviceMenuHover.hovered
                enabled: controlCenter.audioOutputMenuOpen && controlCenter.audioOutputs.length > 0
                visible: enabled || opacity > 0
                opacity: enabled ? 1 : 0
                scale: enabled ? 1 : 0.94
                transformOrigin: Item.Top
                onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                Component.onDestruction: {
                    if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                }
                Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                HoverHandler { id: outputDeviceMenuHover }

                ListView {
                    id: outputDeviceList
                    anchors.fill: parent
                    anchors.margins: 4
                    model: controlCenter.audioOutputs
                    interactive: count > 4
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        required property var modelData
                        width: outputDeviceList.width
                        height: 30
                        radius: 14
                        color: modelData.active
                            ? (themeRoot.panelBlurEnabled ? themeRoot.panelInsetHoverColor : "#181818")
                            : (outputDeviceMouse.containsMouse
                                ? (themeRoot.panelBlurEnabled ? themeRoot.panelInsetColor : "#121212")
                                : "transparent")

                        Text {
                            anchors { left: parent.left; right: activeOutputDot.left; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 8 }
                            text: parent.modelData.name
                            color: parent.modelData.active ? "#ffffff" : "#999999"
                            elide: Text.ElideRight
                            font.bold: true
                            font.family: ShellTheme.fontFamily
                            font.pixelSize: controlCenter.secondaryFontSize
                        }

                        Rectangle {
                            id: activeOutputDot
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 10 }
                            width: 6; height: 6; radius: 3
                            color: themeRoot.accentColor
                            visible: parent.modelData.active
                        }

                        MouseArea {
                            cursorShape: Qt.PointingHandCursor
                            id: outputDeviceMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (parent.modelData.active) {
                                    controlCenter.keepOpenAfterAudioDeviceSelection()
                                    controlCenter.closeAudioDeviceMenus()
                                } else {
                                    controlCenter.setAudioDevice("output", parent.modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: inputDeviceMenu
                x: 112; y: 90
                width: 206
                height: Math.min(4, controlCenter.audioInputs.length) * 30 + 8
                radius: 18
                color: themeRoot.panelPopupColor
                border.color: "#202020"
                border.width: 1
                clip: true
                z: 30
                property bool keepsPanelOpen: enabled && inputDeviceMenuHover.hovered
                enabled: controlCenter.audioInputMenuOpen && controlCenter.audioInputs.length > 0
                visible: enabled || opacity > 0
                opacity: enabled ? 1 : 0
                scale: enabled ? 1 : 0.94
                transformOrigin: Item.Top
                onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                Component.onDestruction: {
                    if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                }
                Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                HoverHandler { id: inputDeviceMenuHover }

                ListView {
                    id: inputDeviceList
                    anchors.fill: parent
                    anchors.margins: 4
                    model: controlCenter.audioInputs
                    interactive: count > 4
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        required property var modelData
                        width: inputDeviceList.width
                        height: 30
                        radius: 14
                        color: modelData.active
                            ? (themeRoot.panelBlurEnabled ? themeRoot.panelInsetHoverColor : "#181818")
                            : (inputDeviceMouse.containsMouse
                                ? (themeRoot.panelBlurEnabled ? themeRoot.panelInsetColor : "#121212")
                                : "transparent")

                        Text {
                            anchors { left: parent.left; right: activeInputDot.left; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 8 }
                            text: parent.modelData.name
                            color: parent.modelData.active ? "#ffffff" : "#999999"
                            elide: Text.ElideRight
                            font.bold: true
                            font.family: ShellTheme.fontFamily
                            font.pixelSize: controlCenter.secondaryFontSize
                        }

                        Rectangle {
                            id: activeInputDot
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 10 }
                            width: 6; height: 6; radius: 3
                            color: themeRoot.accentColor
                            visible: parent.modelData.active
                        }

                        MouseArea {
                            cursorShape: Qt.PointingHandCursor
                            id: inputDeviceMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (parent.modelData.active) {
                                    controlCenter.keepOpenAfterAudioDeviceSelection()
                                    controlCenter.closeAudioDeviceMenus()
                                } else {
                                    controlCenter.setAudioDevice("input", parent.modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- ПОЛЗУНОК ДИСПЛЕЯ ---
        Rectangle {
            width: parent.width; height: 74; radius: 24; color: themeRoot.panelCardColor
            HoverHandler {
                cursorShape: Qt.ArrowCursor
                onHoveredChanged: controlCenter.holdPanelOpen(hovered)
                Component.onDestruction: {
                    if (hovered) controlCenter.holdPanelOpen(false)
                }
            }

            Process { id: brightnessSet }
            Process {
                id: brightnessGet
                command: ["brightnessctl", "-m"]
                onStdoutChanged: {
                    let output = stdout.trim()
                    if (output !== "") {
                        let parts = output.split(",")
                        if (parts.length >= 4) {
                            let percent = parseFloat(parts[3].replace("%", "")) / 100.0
                            if (!isNaN(percent) && !displaySlider.pressed) {
                                displaySlider.value = percent
                            }
                        }
                    }
                }
            }

            Timer {
                interval: 1500
                running: controlCenter.isOpen
                    && !controlCenter.wifiMenuOpen
                    && !controlCenter.bluetoothMenuOpen
                    && !controlCenter.nightModeMenuOpen
                    && !controlCenter.powerMenuOpen
                    && !controlCenter.personalizationMenuOpen
                repeat: true
                triggeredOnStart: true
                onTriggered: if (!brightnessGet.running) brightnessGet.running = true
            }

            Item {
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 12; leftMargin: 16; rightMargin: 16 }
                height: 20
                Text { text: "Brightness"; color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize; anchors.left: parent.left }
            }

            Slider {
                id: displaySlider
                property bool keepsPanelOpen: hovered || pressed
                hoverEnabled: true
                anchors { bottom: parent.bottom; bottomMargin: 14; horizontalCenter: parent.horizontalCenter }
                width: parent.width - 28; height: 22
                from: 0.01; to: 1.0; value: 0.5
                onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                Component.onDestruction: {
                    if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                }

                background: Rectangle {
                    x: displaySlider.leftPadding
                    y: displaySlider.topPadding + (displaySlider.availableHeight - height) / 2
                    width: displaySlider.availableWidth; height: 22; radius: 11; color: themeRoot.panelTrackColor
                    clip: true

                    Rectangle {
                        width: displaySlider.visualPosition * (displaySlider.availableWidth - displaySlider.handle.width)
                               + displaySlider.handle.width / 2
                        height: parent.height
                        radius: 0
                        topLeftRadius: parent.radius
                        bottomLeftRadius: parent.radius
                        color: themeRoot.accentColor
                    }
                }
                handle: Rectangle {
                    x: displaySlider.leftPadding + displaySlider.visualPosition * (displaySlider.availableWidth - width)
                    y: displaySlider.topPadding + (displaySlider.availableHeight - height) / 2
                    width: 22; height: 22; radius: 11; color: "#ffffff"
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
                onMoved: {
                    let percent = Math.round(value * 100)
                    brightnessSet.command = ["brightnessctl", "set", percent + "%"]
                    brightnessSet.running = true
                }
            }
        }

    }

    NotificationHistoryPanel {
        id: notificationHistory
        anchors.fill: parent
        anchors.margins: 16
        visible: controlCenter.isOpen && controlCenter.notificationMenuOpen
        onVisibleChanged: expanded = visible
        entries: themeRoot.notificationHistory
        resolveSource: entry => themeRoot.notificationSource(entry.desktopEntry, entry.app)
        accentColor: themeRoot.accentColor
        cardColor: themeRoot.panelCardColor
        doNotDisturb: themeRoot.doNotDisturb
        onBackRequested: controlCenter.notificationMenuOpen = false
        onToggleExpandedRequested: expanded = !expanded
        onSourceRequested: source => {
            controlCenter.isOpen = false
            themeRoot.openNotificationSource(source)
        }
        onClearRequested: {
            themeRoot.clearNotificationHistory()
        }
        onDoNotDisturbToggleRequested: {
            themeRoot.doNotDisturb = !themeRoot.doNotDisturb
            themeRoot.saveNotificationSettings()
        }
    }

    Column {
        id: personalizationMenu
        anchors.fill: parent
        anchors.margins: 16
        spacing: 8
        visible: controlCenter.personalizationMenuOpen

        Item {
            width: parent.width; height: 108

            Rectangle {
                anchors { top: parent.top; left: parent.left; right: parent.right }
                height: 52; radius: 26; color: themeRoot.panelCardColor

                Rectangle {
                    anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                    width: 40; height: 40; radius: 20
                    color: themeRoot.accentColor

                    Canvas {
                        anchors.centerIn: parent
                        width: 22; height: 22
                        onPaint: {
                            let ctx = getContext("2d")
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
                        cursorShape: Qt.PointingHandCursor
                        anchors.fill: parent
                        onClicked: controlCenter.personalizationMenuOpen = false
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Palette"; color: "#ffffff"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Path/To/Palette"; color: "#666666"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize
                    }
                }
            }

            Row {
                anchors { left: parent.left; bottom: parent.bottom; leftMargin: 6 }
                spacing: 18

                Repeater {
                    model: controlCenter.accentPalette
                    Rectangle {
                        required property string modelData
                        width: 40; height: 40; radius: 20
                        color: modelData
                        border.width: themeRoot.accentColor.toLowerCase() === modelData.toLowerCase() ? 2 : 0
                        border.color: "#ffffff"
                        scale: accentMouse.pressed ? 0.88 : 1

                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                        MouseArea {
                            cursorShape: Qt.PointingHandCursor
                            id: accentMouse
                            anchors.fill: parent
                            onClicked: {
                                controlCenter.customAccentOpen = false
                                controlCenter.setAccent(parent.modelData)
                            }
                        }
                    }
                }

                Rectangle {
                    width: 40; height: 40; radius: 20; color: themeRoot.panelCardColor
                    Text {
                        anchors.centerIn: parent
                        text: "+"; color: "#050505"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 34
                    }
                    MouseArea {
                        cursorShape: Qt.PointingHandCursor
                        anchors.fill: parent
                        onClicked: controlCenter.toggleCustomAccent()
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: controlCenter.customAccentOpen ? 48 : 0
            radius: 22; color: themeRoot.panelCardColor
            opacity: controlCenter.customAccentOpen ? 1 : 0
            visible: height > 0
            clip: true

            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 150 } }

            HoverHandler {
                onHoveredChanged: controlCenter.holdPanelOpen(hovered)
                Component.onDestruction: {
                    if (hovered) controlCenter.holdPanelOpen(false)
                }
            }

            Text {
                anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                text: "Custom color"
                color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }

            TextField {
                id: customAccentField
                anchors { right: applyAccentButton.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                width: 104; height: 30
                text: controlCenter.customAccentText
                color: "#ffffff"; placeholderText: "#25d8a3"; placeholderTextColor: "#666666"
                font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                horizontalAlignment: TextInput.AlignHCenter
                selectByMouse: true; padding: 0
                validator: RegularExpressionValidator { regularExpression: /^#[0-9a-fA-F]{6}$/ }
                background: Rectangle { radius: 15; color: themeRoot.panelFieldColor; border.width: 1; border.color: customAccentField.activeFocus ? themeRoot.accentColor : "#303030" }
                onTextEdited: controlCenter.customAccentText = text
                onAccepted: controlCenter.setAccent(text)
            }

            Rectangle {
                id: applyAccentButton
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                width: 58; height: 30; radius: 15
                color: customAccentField.acceptableInput ? themeRoot.accentColor : "#262626"

                Text {
                    anchors.centerIn: parent
                    text: "Apply"
                    color: customAccentField.acceptableInput ? "#050505" : "#777777"
                    font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize
                }

                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    enabled: customAccentField.acceptableInput
                    onClicked: controlCenter.setAccent(customAccentField.text)
                }
            }
        }

        Rectangle {
            id: wallpaperDirectoryHeader
            width: parent.width; height: 52; radius: 26; color: themeRoot.panelCardColor

            Column {
                anchors.centerIn: parent

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Wallpaper"; color: "#ffffff"
                    font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: wallpaperDirectoryPath.implicitHeight
                    spacing: 4

                    Text {
                        id: wallpaperDirectoryPath
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, Math.min(implicitWidth, wallpaperDirectoryHeader.width - 56))
                        text: controlCenter.themeRoot.resolvedWallpaperDirectory
                            || controlCenter.themeRoot.wallpaperDirectory || "Wallpaper folder"
                        color: "#666666"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize
                        elide: Text.ElideMiddle
                    }

                    EditButton {
                        anchors.verticalCenter: parent.verticalCenter
                        hoverColor: controlCenter.themeRoot.panelInsetHoverColor
                        Accessible.name: "Edit wallpaper folder"
                        onClicked: controlCenter.toggleWallpaperDirectoryEditor()
                    }
                }
            }
        }

        Rectangle {
            id: wallpaperDirectoryEditor
            width: parent.width
            implicitHeight: 52
            height: controlCenter.wallpaperDirectoryEditing ? implicitHeight : 0
            visible: controlCenter.wallpaperDirectoryEditing || height > 0
            clip: true
            radius: 24
            color: themeRoot.panelCardColor

            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            Text {
                anchors { left: wallpaperDirectoryField.left; right: parent.right; rightMargin: 12; top: parent.top; topMargin: 3 }
                text: controlCenter.themeRoot.wallpaperDirectoryError
                visible: text !== ""
                color: "#ed7575"
                font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize
                elide: Text.ElideRight
            }

            TextField {
                id: wallpaperDirectoryField
                anchors {
                    left: parent.left; leftMargin: 8
                    right: saveWallpaperDirectory.left; rightMargin: 8
                    verticalCenter: parent.verticalCenter
                    verticalCenterOffset: controlCenter.themeRoot.wallpaperDirectoryError ? 7 : 0
                }
                height: 30
                Accessible.name: "Wallpaper folder"
                placeholderText: controlCenter.themeRoot.resolvedWallpaperDirectory || "/path/to/wallpapers"
                placeholderTextColor: "#888888"
                color: "#ffffff"
                font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize
                selectByMouse: true
                leftPadding: 8; rightPadding: 8; topPadding: 0; bottomPadding: 0
                background: Rectangle {
                    radius: 14
                    color: controlCenter.themeRoot.panelFieldColor
                    border.color: wallpaperDirectoryField.activeFocus ? controlCenter.themeRoot.accentColor : "#303030"
                }
                onAccepted: controlCenter.saveWallpaperDirectory()
                Keys.onEscapePressed: controlCenter.wallpaperDirectoryEditing = false
            }

            Button {
                id: saveWallpaperDirectory
                anchors { right: parent.right; rightMargin: 8; verticalCenter: wallpaperDirectoryField.verticalCenter }
                width: 58; height: 28
                text: "Save"
                enabled: !controlCenter.themeRoot.wallpaperCatalogBusy
                font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize; font.bold: true
                contentItem: Text {
                    text: saveWallpaperDirectory.text
                    font: saveWallpaperDirectory.font
                    color: saveWallpaperDirectory.enabled ? "#050505" : "#888888"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: 14
                    color: saveWallpaperDirectory.enabled ? controlCenter.themeRoot.accentColor : "#262626"
                }
                onClicked: controlCenter.saveWallpaperDirectory()
            }
        }

        Item {
            id: wallpaperCarousel
            property real position: 0
            width: parent.width; height: 152
            clip: true

            NumberAnimation {
                id: wallpaperSlide
                target: wallpaperCarousel
                property: "position"
                duration: 380
                easing.type: Easing.OutCubic
            }

            Repeater {
                model: controlCenter.wallpapers

                delegate: Rectangle {
                    id: wallpaperCard
                    required property string modelData
                    required property int index
                    readonly property real offset: controlCenter.wallpaperOffset(index, wallpaperCarousel.position)
                    readonly property real distance: Math.abs(offset)
                    readonly property real sizeFactor: Math.max(0, 1 - distance)
                    width: 270
                    height: 152
                    x: (wallpaperCarousel.width - width) / 2
                        + offset * 261
                    y: 0
                    z: 100 - distance
                    visible: x < wallpaperCarousel.width && x + width > 0
                    radius: 22
                    color: themeRoot.panelCardColor
                    border.width: controlCenter.selectedWallpaper === modelData ? 2 : 0
                    border.color: themeRoot.accentColor
                    clip: true
                    scale: (0.82 + 0.18 * sizeFactor)
                        * (wallpaperMouse.pressed ? 0.97 : 1)

                    Behavior on border.width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    ClippingRectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: themeRoot.panelCardColor

                        Image {
                            anchors.fill: parent
                            source: "file://" + wallpaperCard.modelData.split("/").map(encodeURIComponent).join("/")
                            sourceSize.width: 540
                            sourceSize.height: 304
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: "transparent"
                        border.width: controlCenter.selectedWallpaper === parent.modelData ? 2 : 0
                        border.color: themeRoot.accentColor
                        z: 3

                        Behavior on border.width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        cursorShape: Qt.PointingHandCursor
                        id: wallpaperMouse
                        anchors.fill: parent
                        z: 4
                        onClicked: controlCenter.themeRoot.applyWallpaper(wallpaperCard.modelData)
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: controlCenter.wallpapers.length === 0
                text: "No images in the wallpaper folder"
                color: "#777777"; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }
        }

        Rectangle {
            width: parent.width; height: 36; radius: 18; color: themeRoot.panelCardColor

            Text {
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: "Smart Palette"
                color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }

            Rectangle {
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                width: 48; height: 28; radius: 14
                color: themeRoot.smartPaletteEnabled ? themeRoot.accentColor : "#303030"
                Behavior on color { ColorAnimation { duration: 180 } }

                Rectangle {
                    width: 24; height: 24; radius: 12; color: "#ffffff"
                    x: themeRoot.smartPaletteEnabled ? parent.width - width - 2 : 2
                    anchors.verticalCenter: parent.verticalCenter
                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }

                MouseArea { cursorShape: Qt.PointingHandCursor; anchors.fill: parent; onClicked: controlCenter.toggleSmartPalette() }
            }
        }

        Rectangle {
            width: parent.width; height: 36; radius: 18; color: themeRoot.panelCardColor

            Text {
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: "Panel blur"
                color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }

            Rectangle {
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                width: 48; height: 28; radius: 14
                color: themeRoot.panelBlurEnabled ? themeRoot.accentColor : "#303030"
                Behavior on color { ColorAnimation { duration: 180 } }

                Rectangle {
                    width: 24; height: 24; radius: 12; color: "#ffffff"
                    x: themeRoot.panelBlurEnabled ? parent.width - width - 2 : 2
                    anchors.verticalCenter: parent.verticalCenter
                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    onClicked: {
                        themeRoot.panelBlurEnabled = !themeRoot.panelBlurEnabled
                        themeRoot.savePersonalizationSettings()
                    }
                }
            }
        }

        Rectangle {
            width: parent.width; height: 36; radius: 18; color: themeRoot.panelCardColor

            Text {
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: "Accent background"
                color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }

            Rectangle {
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                width: 48; height: 28; radius: 14
                color: themeRoot.panelAccentBackground ? themeRoot.accentColor : "#303030"
                Behavior on color { ColorAnimation { duration: 180 } }

                Rectangle {
                    width: 24; height: 24; radius: 12; color: "#ffffff"
                    x: themeRoot.panelAccentBackground ? parent.width - width - 2 : 2
                    anchors.verticalCenter: parent.verticalCenter
                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    onClicked: {
                        themeRoot.panelAccentBackground = !themeRoot.panelAccentBackground
                        themeRoot.savePersonalizationSettings()
                    }
                }
            }
        }

        Rectangle {
            width: parent.width; height: 36; radius: 18; color: themeRoot.panelCardColor
            Text {
                id: fontLabel
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: "Font"
                color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }
            Text {
                anchors { right: editFont.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                width: Math.max(0, Math.min(implicitWidth, editFont.x - fontLabel.x - fontLabel.width - 18))
                text: ShellTheme.fontFamily
                color: "#777777"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                elide: Text.ElideRight
            }
            EditButton {
                id: editFont
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                hoverColor: controlCenter.themeRoot.panelInsetHoverColor
                Accessible.name: "Choose interface font"
                onClicked: controlCenter.toggleFontPicker()
            }
        }

        Rectangle {
            id: fontPicker
            width: parent.width
            implicitHeight: 120
            height: controlCenter.fontPickerOpen ? implicitHeight : 0
            visible: controlCenter.fontPickerOpen || height > 0
            clip: true
            radius: 20
            color: controlCenter.themeRoot.panelCardColor
            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            TextField {
                id: fontSearch
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 8 }
                height: 30
                Accessible.name: "Search fonts"
                placeholderText: "Search fonts"
                placeholderTextColor: "#888888"
                color: "#ffffff"
                font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                selectByMouse: true
                leftPadding: 10; rightPadding: 10; topPadding: 0; bottomPadding: 0
                background: Rectangle {
                    radius: 15
                    color: controlCenter.themeRoot.panelFieldColor
                    border.color: fontSearch.activeFocus ? controlCenter.themeRoot.accentColor : "#303030"
                }
                onTextEdited: {
                    fontList.currentIndex = controlCenter.matchingFonts.length ? 0 : -1
                    fontList.positionViewAtBeginning()
                }
                onAccepted: {
                    const family = controlCenter.matchingFonts[fontList.currentIndex]
                    if (family)
                        controlCenter.selectFont(family)
                }
                Keys.onEscapePressed: controlCenter.fontPickerOpen = false
                Keys.onDownPressed: fontList.incrementCurrentIndex()
                Keys.onUpPressed: fontList.decrementCurrentIndex()
            }

            ListView {
                id: fontList
                anchors { top: fontSearch.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8; topMargin: 4 }
                model: controlCenter.matchingFonts
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: ItemDelegate {
                    id: fontChoice
                    required property string modelData
                    required property int index
                    width: fontList.width - 8
                    height: 34
                    text: modelData === ShellTheme.defaultFontFamily ? modelData + " (default)" : modelData
                    highlighted: index === fontList.currentIndex
                    font.family: modelData; font.pixelSize: controlCenter.secondaryFontSize
                    onClicked: controlCenter.selectFont(modelData)
                    contentItem: Text {
                        text: fontChoice.text; font: fontChoice.font
                        color: fontChoice.modelData === ShellTheme.fontFamily ? controlCenter.themeRoot.accentColor : "#ffffff"
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 12
                        color: fontChoice.highlighted || fontChoice.hovered
                            ? controlCenter.themeRoot.panelInsetHoverColor : "transparent"
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: fontList.count === 0
                    text: "No matching fonts"
                    color: "#888888"
                    font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                }
            }
        }

    }

    Column {
        id: powerMenu
        anchors.fill: parent
        anchors.margins: 16
        spacing: 8
        visible: controlCenter.powerMenuOpen

        Rectangle {
            width: parent.width; height: 52; radius: 24; color: themeRoot.panelCardColor

            Rectangle {
                width: 40; height: 40; radius: 20
                anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                color: themeRoot.accentColor

                Canvas {
                    anchors.centerIn: parent
                    width: 22; height: 22
                    onPaint: {
                        let ctx = getContext("2d")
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

                MouseArea { cursorShape: Qt.PointingHandCursor; anchors.fill: parent; onClicked: controlCenter.powerMenuOpen = false }
            }

            Row {
                anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; leftMargin: 46; rightMargin: 26 }
                spacing: 1

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: (parent.width - 2) / 3; spacing: 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Memory"; color: "#ffffff"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: controlCenter.memoryUsedGiB.toFixed(1) + " Gib"
                        color: "#e8d79a"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: (parent.width - 2) / 3; spacing: 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Battery"; color: "#ffffff"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: controlCenter.batteryPresent ? controlCenter.batteryPercent + " %" : "—"
                        color: "#777777"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: (parent.width - 2) / 3; spacing: 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Processor"; color: "#ffffff"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: controlCenter.processorUsage + "%"
                        color: controlCenter.processorUsage >= 85
                            ? "#ff3048"
                            : (controlCenter.processorUsage >= 60 ? "#f0c45e" : themeRoot.accentColor)
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                    }
                }
            }
        }

        Rectangle {
            width: parent.width; height: 80; radius: 24; color: themeRoot.panelCardColor

            Text {
                anchors { top: parent.top; left: parent.left; topMargin: 12; leftMargin: 16 }
                text: "Power mode"; color: "#ffffff"
                font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
            }

            Row {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 14; rightMargin: 14; bottomMargin: 14 }
                height: 25; spacing: 4

                Repeater {
                    model: [
                        { label: "Eco", profile: "power-saver" },
                        { label: "Balance", profile: "balanced" },
                        { label: "Turbo", profile: "performance" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool selected: controlCenter.powerProfile === modelData.profile
                        width: (parent.width - 8) / 3; height: 25; radius: 13
                        color: selected ? themeRoot.accentColor : themeRoot.panelTrackColor
                        Behavior on color { ColorAnimation { duration: 160 } }

                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData.label
                            color: parent.selected ? "#050505" : "#8a8a8a"
                            font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                        }

                        MouseArea {
                            cursorShape: Qt.PointingHandCursor
                            anchors.fill: parent
                            onClicked: controlCenter.setPowerProfile(parent.modelData.profile)
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width; height: 106; radius: 24; color: themeRoot.panelCardColor

            Text {
                anchors { top: parent.top; left: parent.left; topMargin: 13; leftMargin: 16 }
                text: controlCenter.batteryStatus === "charging"
                    ? "Charging"
                    : (controlCenter.batteryStatus === "full" ? "Fully charged" : "Battery")
                color: "#ffffff"
                font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
            }
            Text {
                anchors { top: parent.top; right: parent.right; topMargin: 13; rightMargin: 16 }
                text: controlCenter.batteryPresent ? controlCenter.batteryPercent + "%" : "—"
                color: "#ffffff"
                font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }

            Rectangle {
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 16; rightMargin: 16; topMargin: 42 }
                height: 22; radius: 11; color: themeRoot.panelTrackColor; clip: true
                Rectangle {
                    width: controlCenter.batteryPresent ? parent.width * Math.min(100, controlCenter.batteryPercent) / 100 : 0
                    height: parent.height; radius: 11; color: themeRoot.accentColor
                    Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                }
            }

            Text {
                anchors { left: parent.left; bottom: parent.bottom; leftMargin: 16; bottomMargin: 12 }
                text: controlCenter.batteryTimeText()
                color: "#777777"
                font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }
        }

        Rectangle {
            width: parent.width; height: 74; radius: 24; color: themeRoot.panelCardColor

            Text {
                anchors { top: parent.top; left: parent.left; topMargin: 12; leftMargin: 16 }
                text: "Battery draining"; color: "#ffffff"
                font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
            }
            Text {
                anchors { top: parent.top; right: parent.right; topMargin: 12; rightMargin: 16 }
                text: controlCenter.batteryPresent ? controlCenter.batteryHealth + "%" : "—"
                color: "#ffffff"
                font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }

            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 14; rightMargin: 14; bottomMargin: 14 }
                height: 22; radius: 11; color: themeRoot.panelTrackColor; clip: true
                Rectangle {
                    width: controlCenter.batteryPresent ? parent.width * Math.min(100, controlCenter.batteryHealth) / 100 : 0
                    height: parent.height; radius: 11; color: themeRoot.accentColor
                    Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                }
            }
        }
    }

    Column {
        id: wifiMenu
        anchors.fill: parent; anchors.margins: 16; spacing: 8
        visible: controlCenter.wifiMenuOpen

        Rectangle {
            width: parent.width; height: 52; radius: 24; color: themeRoot.panelCardColor

            Rectangle {
                width: 40; height: 40; radius: 20
                anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                color: themeRoot.accentColor

                Canvas {
                    anchors.centerIn: parent
                    width: 22; height: 22
                    onPaint: {
                        let ctx = getContext("2d")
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

                MouseArea { cursorShape: Qt.PointingHandCursor; anchors.fill: parent; onClicked: controlCenter.wifiMenuOpen = false }
            }

            Column {
                anchors.centerIn: parent; spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: controlCenter.wifiEnabled
                        ? (controlCenter.wifiSsid || controlCenter.wifiConnection || "Not connected")
                        : "Wi-Fi is off"
                    color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 22
                    visible: controlCenter.wifiActionMessage === ""
                        && controlCenter.wifiEnabled
                        && (controlCenter.wifiSsid !== "" || controlCenter.wifiConnection !== "")
                    Text { text: "Ip : " + controlCenter.wifiIp; color: "#707070"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize }
                    Text { text: controlCenter.wifiSignal + " %"; color: "#707070"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize }
                    Text { text: controlCenter.wifiBand; color: "#707070"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: controlCenter.wifiActionMessage !== ""
                    width: 300
                    text: controlCenter.wifiActionMessage
                    color: "#707070"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                anchors { top: parent.top; right: parent.right; bottom: parent.bottom }
                width: parent.width - 52
                onClicked: controlCenter.wifiMenuOpen = false
            }
        }

        Rectangle {
            width: parent.width; height: controlCenter.wifiSavedBlockHeight; radius: 24; color: themeRoot.panelCardColor
            Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

            Text {
                id: savedNetworksTitle
                anchors { top: parent.top; left: parent.left; topMargin: 12; leftMargin: 16 }
                text: "Saved"; color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
            }

            ListView {
                anchors { top: savedNetworksTitle.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; topMargin: 5; leftMargin: 16; rightMargin: 16; bottomMargin: 10 }
                clip: true
                model: controlCenter.wifiAvailableSavedNetworks
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: savedNetworkRow
                    required property var modelData
                    readonly property bool activeNetwork: controlCenter.savedNetworkIsActive(modelData.name)
                    readonly property bool connectingNetwork: modelData.name === controlCenter.wifiConnectingSsid
                    width: ListView.view.width; height: 24; radius: 12
                    color: savedNetworkMouse.containsMouse ? themeRoot.panelInsetHoverColor : themeRoot.panelInsetColor

                    Text {
                        anchors { left: parent.left; leftMargin: 10; right: savedNetworkStatus.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        text: savedNetworkRow.modelData.name
                        color: "#aaaaaa"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                        elide: Text.ElideRight
                    }

                    Text {
                        id: savedNetworkStatus
                        anchors { right: savedNetworkSwitch.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        width: 92
                        text: savedNetworkRow.connectingNetwork ? "Connecting…" : (savedNetworkRow.activeNetwork ? "Connected" : "")
                        color: "#3f3f3f"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        id: savedNetworkSwitch
                        anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
                        width: 36; height: 18; radius: 9
                        color: savedNetworkRow.activeNetwork || savedNetworkRow.connectingNetwork ? themeRoot.accentColor : "#262626"
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }

                    MouseArea {
                        cursorShape: Qt.PointingHandCursor
                        id: savedNetworkMouse
                        property bool keepsPanelOpen: containsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                        Component.onDestruction: {
                            if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                        }
                        onClicked: controlCenter.activateSavedNetwork(savedNetworkRow.modelData.name)
                    }
                }
            }

            Text {
                anchors { top: savedNetworksTitle.bottom; left: parent.left; topMargin: 8; leftMargin: 16 }
                visible: controlCenter.wifiAvailableSavedNetworks.length === 0
                text: "No saved networks nearby"; color: "#777777"; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }
        }

        Rectangle {
            width: parent.width; height: controlCenter.wifiNewBlockHeight; radius: 24; color: themeRoot.panelCardColor
            Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

            Text {
                id: newNetworksTitle
                anchors { top: parent.top; left: parent.left; topMargin: 12; leftMargin: 16 }
                text: "New connection"; color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
            }

            ListView {
                anchors { top: newNetworksTitle.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; topMargin: 5; leftMargin: 16; rightMargin: 16; bottomMargin: 10 }
                clip: true
                model: controlCenter.wifiNewNetworks
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: newNetworkRow
                    required property var modelData
                    readonly property bool connectingNetwork: modelData.ssid === controlCenter.wifiConnectingSsid
                    width: ListView.view.width; height: 24; radius: 12
                    color: newNetworkMouse.containsMouse ? themeRoot.panelInsetHoverColor : themeRoot.panelInsetColor

                    Text {
                        anchors { left: parent.left; leftMargin: 10; right: newNetworkStatus.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        text: newNetworkRow.modelData.ssid
                        color: "#aaaaaa"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                        elide: Text.ElideRight
                    }

                    Text {
                        id: newNetworkStatus
                        anchors { right: newNetworkSwitch.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        width: 92
                        text: newNetworkRow.connectingNetwork ? "Connecting…" : ""
                        color: "#3f3f3f"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        id: newNetworkSwitch
                        anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
                        width: 36; height: 18; radius: 9
                        color: newNetworkRow.connectingNetwork ? themeRoot.accentColor : "#262626"
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }

                    MouseArea {
                        cursorShape: Qt.PointingHandCursor
                        id: newNetworkMouse
                        property bool keepsPanelOpen: containsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                        Component.onDestruction: {
                            if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                        }
                        onClicked: controlCenter.requestVisibleNetwork(newNetworkRow.modelData)
                    }
                }
            }

            Text {
                anchors { top: newNetworksTitle.bottom; left: parent.left; topMargin: 8; leftMargin: 16 }
                visible: controlCenter.wifiNewNetworks.length === 0
                text: controlCenter.wifiEnabled ? "No new networks" : "Turn Wi-Fi on to scan"
                color: "#777777"; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }
        }
    }

    Column {
        id: bluetoothMenu
        anchors.fill: parent; anchors.margins: 16; spacing: 8
        visible: controlCenter.bluetoothMenuOpen

        Rectangle {
            width: parent.width; height: 52; radius: 24; color: themeRoot.panelCardColor

            Rectangle {
                width: 40; height: 40; radius: 20
                anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                color: themeRoot.accentColor

                Canvas {
                    anchors.centerIn: parent
                    width: 22; height: 22
                    onPaint: {
                        let ctx = getContext("2d")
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

                MouseArea { cursorShape: Qt.PointingHandCursor; anchors.fill: parent; onClicked: controlCenter.bluetoothMenuOpen = false }
            }

            Column {
                anchors.centerIn: parent; spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: controlCenter.bluetoothEnabled
                        ? (controlCenter.bluetoothCurrentName || "Not connected")
                        : "Bluetooth is off"
                    color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 22
                    visible: controlCenter.bluetoothActionMessage === ""
                        && controlCenter.bluetoothCurrentAddress !== ""
                    Text {
                        text: controlCenter.bluetoothCurrentType
                        color: "#707070"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                    }
                    Text {
                        visible: controlCenter.bluetoothCurrentBattery >= 0
                        text: controlCenter.bluetoothCurrentBattery + " %"
                        color: "#707070"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: controlCenter.bluetoothActionMessage !== ""
                    width: 280
                    text: controlCenter.bluetoothActionMessage
                    color: "#707070"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                anchors { top: parent.top; right: parent.right; bottom: parent.bottom }
                width: parent.width - 52
                onClicked: controlCenter.bluetoothMenuOpen = false
            }
        }

        Rectangle {
            width: parent.width; height: controlCenter.bluetoothSavedBlockHeight; radius: 24; color: themeRoot.panelCardColor
            Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

            Text {
                id: savedBluetoothTitle
                anchors { top: parent.top; left: parent.left; topMargin: 12; leftMargin: 16 }
                text: "Saved"; color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
            }

            ListView {
                anchors { top: savedBluetoothTitle.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; topMargin: 5; leftMargin: 16; rightMargin: 16; bottomMargin: 10 }
                clip: true
                model: controlCenter.bluetoothSavedDevices
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: savedBluetoothRow
                    required property var modelData
                    readonly property bool connectedDevice: controlCenter.bluetoothIsConnected(modelData.address)
                    readonly property bool pendingDevice: modelData.address === controlCenter.bluetoothPendingAddress
                    width: ListView.view.width; height: 24; radius: 12
                    color: savedBluetoothMouse.containsMouse ? themeRoot.panelInsetHoverColor : themeRoot.panelInsetColor

                    Text {
                        anchors { left: parent.left; leftMargin: 10; right: savedBluetoothStatus.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        text: savedBluetoothRow.modelData.name
                        color: "#aaaaaa"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                        elide: Text.ElideRight
                    }

                    Text {
                        id: savedBluetoothStatus
                        anchors { right: savedBluetoothSwitch.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        width: 92
                        text: savedBluetoothRow.pendingDevice
                            ? (savedBluetoothRow.connectedDevice ? "Disconnecting…" : "Connecting…")
                            : (savedBluetoothRow.connectedDevice ? "Connected" : "")
                        color: "#3f3f3f"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        id: savedBluetoothSwitch
                        anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
                        width: 36; height: 18; radius: 9
                        color: savedBluetoothRow.connectedDevice || savedBluetoothRow.pendingDevice ? themeRoot.accentColor : "#262626"
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }

                    MouseArea {
                        cursorShape: Qt.PointingHandCursor
                        id: savedBluetoothMouse
                        property bool keepsPanelOpen: containsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                        Component.onDestruction: {
                            if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                        }
                        onClicked: controlCenter.activateBluetoothDevice(savedBluetoothRow.modelData)
                    }
                }
            }

            Text {
                anchors { top: savedBluetoothTitle.bottom; left: parent.left; topMargin: 8; leftMargin: 16 }
                visible: controlCenter.bluetoothSavedDevices.length === 0
                text: "No saved devices"
                color: "#777777"; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }
        }

        Rectangle {
            width: parent.width; height: controlCenter.bluetoothNewBlockHeight; radius: 24; color: themeRoot.panelCardColor
            Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

            Text {
                id: newBluetoothTitle
                anchors { top: parent.top; left: parent.left; topMargin: 12; leftMargin: 16 }
                text: "New pair"; color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
            }

            ListView {
                anchors { top: newBluetoothTitle.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; topMargin: 5; leftMargin: 16; rightMargin: 16; bottomMargin: 10 }
                clip: true
                model: controlCenter.bluetoothNewDevices
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: newBluetoothRow
                    required property var modelData
                    readonly property bool pairingDevice: modelData.address === controlCenter.bluetoothPendingAddress
                    width: ListView.view.width; height: 24; radius: 12
                    color: newBluetoothMouse.containsMouse ? themeRoot.panelInsetHoverColor : themeRoot.panelInsetColor

                    Text {
                        anchors { left: parent.left; leftMargin: 10; right: newBluetoothStatus.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        text: newBluetoothRow.modelData.name
                        color: "#aaaaaa"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                        elide: Text.ElideRight
                    }

                    Text {
                        id: newBluetoothStatus
                        anchors { right: newBluetoothSwitch.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        width: 92
                        text: newBluetoothRow.pairingDevice ? "Pairing…" : ""
                        color: "#3f3f3f"
                        font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        id: newBluetoothSwitch
                        anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
                        width: 36; height: 18; radius: 9
                        color: newBluetoothRow.pairingDevice ? themeRoot.accentColor : "#262626"
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }

                    MouseArea {
                        cursorShape: Qt.PointingHandCursor
                        id: newBluetoothMouse
                        property bool keepsPanelOpen: containsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                        Component.onDestruction: {
                            if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                        }
                        onClicked: controlCenter.pairBluetoothDevice(newBluetoothRow.modelData)
                    }
                }
            }

            Text {
                anchors { top: newBluetoothTitle.bottom; left: parent.left; topMargin: 8; leftMargin: 16 }
                visible: controlCenter.bluetoothNewDevices.length === 0
                text: controlCenter.bluetoothEnabled ? "No new devices" : "Turn Bluetooth on to scan"
                color: "#777777"; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
            }
        }
    }

    Column {
        id: nightModeMenu
        anchors.fill: parent
        anchors.margins: 16
        spacing: 8
        visible: controlCenter.nightModeMenuOpen

        Rectangle {
            width: parent.width; height: 52; radius: 26
            color: themeRoot.panelCardColor

            BackButton {
                anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                color: themeRoot.accentColor
                onClicked: controlCenter.nightModeMenuOpen = false
            }

            Text {
                anchors.centerIn: parent
                text: "Night mode"
                color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 18
            }
        }

        Rectangle {
            width: parent.width; height: 160; radius: 24
            color: themeRoot.panelCardColor

            Text {
                anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 13 }
                text: "Warmness · " + controlCenter.nightModeTemperature + " K"
                color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 16
            }

            Slider {
                id: nightWarmthSlider
                property bool keepsPanelOpen: hovered || pressed
                hoverEnabled: true
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 42; leftMargin: 12; rightMargin: 12 }
                height: 44
                from: 3000; to: 6500; stepSize: 100
                value: controlCenter.nightModeTemperature
                onKeepsPanelOpenChanged: controlCenter.holdPanelOpen(keepsPanelOpen)
                Component.onDestruction: {
                    if (keepsPanelOpen) controlCenter.holdPanelOpen(false)
                }

                background: Rectangle {
                    x: nightWarmthSlider.leftPadding
                    y: nightWarmthSlider.topPadding + nightWarmthSlider.availableHeight / 2 - height / 2
                    width: nightWarmthSlider.availableWidth; height: 44; radius: 22
                    color: themeRoot.panelTrackColor
                    clip: true

                    Rectangle {
                        width: nightWarmthSlider.visualPosition * (nightWarmthSlider.availableWidth - nightWarmthSlider.handle.width)
                               + nightWarmthSlider.handle.width / 2
                        height: parent.height
                        radius: 0
                        topLeftRadius: parent.radius
                        bottomLeftRadius: parent.radius
                        color: themeRoot.accentColor
                    }
                }

                handle: Rectangle {
                    x: nightWarmthSlider.leftPadding + nightWarmthSlider.visualPosition * (nightWarmthSlider.availableWidth - width)
                    y: nightWarmthSlider.topPadding + nightWarmthSlider.availableHeight / 2 - height / 2
                    width: 44; height: 44; radius: 22; color: "#ffffff"
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }

                onMoved: controlCenter.nightModeTemperature = Math.round(value / 100) * 100
                onPressedChanged: {
                    if (!pressed) {
                        controlCenter.saveNightModeSettings()
                        controlCenter.restartNightMode()
                    }
                }
            }

            Rectangle {
                id: nightScheduleSwitch
                anchors { left: parent.left; bottom: parent.bottom; leftMargin: 14; bottomMargin: 22 }
                width: 76; height: 40; radius: 20
                color: controlCenter.nightModeScheduleEnabled ? themeRoot.accentColor : "#262626"
                Behavior on color { ColorAnimation { duration: 180 } }

                Rectangle {
                    width: 40; height: 40; radius: 20; color: "#ffffff"
                    x: controlCenter.nightModeScheduleEnabled ? parent.width - width : 0
                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    onClicked: controlCenter.setNightModeSchedule(!controlCenter.nightModeScheduleEnabled)
                }
            }

            Column {
                anchors { left: nightScheduleSwitch.right; leftMargin: 52; verticalCenter: nightScheduleSwitch.verticalCenter }
                spacing: 1
                Text { text: "From"; color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 15 }
                Text { text: "To"; color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 15 }
            }

            Column {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: nightScheduleSwitch.verticalCenter }
                spacing: 1

                TextField {
                    id: nightFromField
                    width: 88; height: 22
                    text: controlCenter.nightModeFrom.slice(0, 5)
                    color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 15
                    horizontalAlignment: TextInput.AlignHCenter
                    selectByMouse: true; padding: 0
                    inputMethodHints: Qt.ImhPreferNumbers
                    validator: RegularExpressionValidator { regularExpression: /^([01][0-9]|2[0-3]):[0-5][0-9]$/ }
                    background: Rectangle {
                        color: themeRoot.panelCardColor; radius: 8
                        border.width: 1
                        border.color: nightFromField.activeFocus ? themeRoot.accentColor : "#303030"
                    }
                    onEditingFinished: {
                        if (acceptableInput) {
                            controlCenter.nightModeFrom = text + ":00"
                            controlCenter.saveNightModeSettings()
                            controlCenter.restartNightMode()
                        } else {
                            text = controlCenter.nightModeFrom.slice(0, 5)
                        }
                    }
                }

                TextField {
                    id: nightToField
                    width: 88; height: 22
                    text: controlCenter.nightModeTo.slice(0, 5)
                    color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 15
                    horizontalAlignment: TextInput.AlignHCenter
                    selectByMouse: true; padding: 0
                    inputMethodHints: Qt.ImhPreferNumbers
                    validator: RegularExpressionValidator { regularExpression: /^([01][0-9]|2[0-3]):[0-5][0-9]$/ }
                    background: Rectangle {
                        color: themeRoot.panelCardColor; radius: 8
                        border.width: 1
                        border.color: nightToField.activeFocus ? themeRoot.accentColor : "#303030"
                    }
                    onEditingFinished: {
                        if (acceptableInput) {
                            controlCenter.nightModeTo = text + ":00"
                            controlCenter.saveNightModeSettings()
                            controlCenter.restartNightMode()
                        } else {
                            text = controlCenter.nightModeTo.slice(0, 5)
                        }
                    }
                }
            }

            Text {
                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 2 }
                visible: controlCenter.nightModeError !== ""
                width: parent.width - 24
                text: controlCenter.nightModeError
                color: "#777777"; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize
                horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            }
        }

        Rectangle {
            width: parent.width; height: idleControls.implicitHeight + 24; radius: 24
            color: themeRoot.panelCardColor

            Column {
                id: idleControls
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
                spacing: 4

                Item {
                    width: parent.width; height: 26

                    Text {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        text: "Idle timeout"
                        color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 16
                    }

                    Text {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: "Minutes · 0 = off"
                        color: "#a0a0a0"; font.family: ShellTheme.fontFamily; font.pixelSize: 13
                    }
                }

                Repeater {
                    model: [
                        { action: "dim", label: "Dim screen" },
                        { action: "displayOff", label: "Turn off displays" },
                        { action: "lock", label: "Lock session" },
                        { action: "suspend", label: "Suspend" }
                    ]

                    delegate: Item {
                        id: idleRow
                        required property var modelData
                        width: idleControls.width; height: 36

                        Text {
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            text: idleRow.modelData.label
                            color: "#ffffff"; font.family: ShellTheme.fontFamily; font.pixelSize: 15
                        }

                        TextField {
                            id: idleField
                            readonly property int savedMinutes: themeRoot.idleSettings.minutes[idleRow.modelData.action]
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: 76; height: 32
                            text: savedMinutes.toString()
                            color: "#ffffff"
                            font.family: ShellTheme.fontFamily; font.pixelSize: 15; font.bold: true
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            selectByMouse: true
                            padding: 0
                            inputMethodHints: Qt.ImhDigitsOnly
                            Accessible.name: idleRow.modelData.label
                            validator: IntValidator { bottom: 0; top: themeRoot.idleSettings.maximumMinutes }

                            background: Rectangle {
                                radius: 12
                                color: themeRoot.panelFieldColor
                                border.width: 1
                                border.color: idleField.activeFocus ? themeRoot.accentColor : "#303030"
                            }

                            function commit() {
                                if (acceptableInput)
                                    themeRoot.idleSettings.setMinutes(idleRow.modelData.action, Number(text))
                                if (text !== savedMinutes.toString())
                                    text = Qt.binding(() => savedMinutes.toString())
                            }

                            onAccepted: commit()
                            onActiveFocusChanged: {
                                if (activeFocus) selectAll()
                                else commit()
                            }
                            onVisibleChanged: if (!visible && focus) focus = false
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: controlCenter.wifiPasswordPromptOpen
        color: "#cc000000"
        radius: controlButton.radius
        z: 20

        onVisibleChanged: {
            if (visible) {
                controlButton.closeTimer.stop()
                Qt.callLater(() => {
                    if (!controlCenter.wifiPasswordPromptOpen) return
                    let window = hostWindow.contentItem.window
                    if (window) window.requestActivate()
                    wifiPasswordFocusDelay.restart()
                })
            } else {
                wifiPasswordFocusDelay.stop()
                wifiPasswordField.text = ""
                if (!controlButton.hoverHandler.hovered)
                    controlButton.closeTimer.restart()
            }
        }

        Timer {
            id: wifiPasswordFocusDelay
            interval: 50
            onTriggered: {
                if (controlCenter.wifiPasswordPromptOpen)
                    wifiPasswordField.forceActiveFocus(Qt.MouseFocusReason)
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: controlCenter.wifiPasswordPromptOpen = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: 304; height: 132; radius: 24; color: themeRoot.panelCardColor

            MouseArea { anchors.fill: parent }

            Text {
                anchors { top: parent.top; left: parent.left; topMargin: 14; leftMargin: 16 }
                width: parent.width - 32
                text: "Connect to " + controlCenter.wifiPendingSsid
                color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.primaryFontSize
                elide: Text.ElideRight
            }

            TextField {
                id: wifiPasswordField
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 16; rightMargin: 16; topMargin: 42 }
                height: 34
                placeholderText: "Password"
                echoMode: TextInput.Password
                color: "#ffffff"
                placeholderTextColor: "#666666"
                font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.secondaryFontSize
                enabled: controlCenter.wifiPasswordPromptOpen
                focus: controlCenter.wifiPasswordPromptOpen
                selectByMouse: true
                leftPadding: 12; rightPadding: 12
                background: Rectangle { radius: 17; color: themeRoot.panelFieldColor; border.width: 1; border.color: wifiPasswordField.activeFocus ? themeRoot.accentColor : "#303030" }
                onAccepted: controlCenter.connectVisibleNetwork(controlCenter.wifiPendingSsid, text)
                Keys.onEscapePressed: controlCenter.wifiPasswordPromptOpen = false
            }

            Row {
                anchors { right: parent.right; bottom: parent.bottom; rightMargin: 16; bottomMargin: 12 }
                spacing: 8

                Rectangle {
                    width: 58; height: 26; radius: 13; color: "transparent"
                    border.width: 1; border.color: "#404040"
                    Text { anchors.centerIn: parent; text: "Cancel"; color: "#aaaaaa"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize }
                    MouseArea { cursorShape: Qt.PointingHandCursor; anchors.fill: parent; onClicked: controlCenter.wifiPasswordPromptOpen = false }
                }

                Rectangle {
                    width: 66; height: 26; radius: 13; color: themeRoot.accentColor
                    Text { anchors.centerIn: parent; text: "Connect"; color: "#050505"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: controlCenter.smallFontSize }
                    MouseArea {
                        cursorShape: Qt.PointingHandCursor
                        anchors.fill: parent
                        onClicked: controlCenter.connectVisibleNetwork(controlCenter.wifiPendingSsid, wifiPasswordField.text)
                    }
                }
            }
        }
    }
}
