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

Rectangle {
    id: playerWidget
    property var themeRoot: null
    property var hostWindow: null
    property var settingsPanel: null
    property var centerIsland: null
    property bool expanded: false
    readonly property int targetHeight: expanded ? 160 : 32

    // Внутренние переменные состояния
    property string trackTitle: "Тишина"
    property string trackArtist: ""
    property string trackAlbum: ""
    property string trackArt: ""
    property real trackPosition: 0
    property real trackLength: 0
    property string trackStatus: "Stopped"
    property var availablePlayers: []
    property string selectedPlayer: ""
    property bool sourceMenuOpen: false
    onTrackTitleChanged: publishState()
    onTrackArtistChanged: publishState()
    onTrackAlbumChanged: publishState()
    onTrackArtChanged: publishState()
    onTrackLengthChanged: publishState()
    onTrackStatusChanged: publishState()
    onAvailablePlayersChanged: publishState()
    onSelectedPlayerChanged: publishState()

    function publishState() {
        if (!themeRoot || !hostWindow || !themeRoot.isPrimaryPanel(hostWindow)) return
        themeRoot.playerState = {
            title: trackTitle, artist: trackArtist, album: trackAlbum,
            art: trackArt, length: trackLength, status: trackStatus,
            players: availablePlayers, selected: selectedPlayer
        }
    }

    function syncFromRoot() {
        if (!themeRoot || themeRoot.isPrimaryPanel(hostWindow) || expanded || !themeRoot.playerState) return
        const state = themeRoot.playerState
        trackTitle = state.title
        trackArtist = state.artist
        trackAlbum = state.album
        trackArt = state.art
        trackLength = state.length
        trackStatus = state.status
        availablePlayers = state.players
        selectedPlayer = state.selected
    }

    Connections {
        target: themeRoot
        function onPlayerStateChanged() { playerWidget.syncFromRoot() }
    }
    readonly property bool showCompactArtwork: trackStatus === "Playing" && trackArt !== ""
    readonly property var playerChoices: {
        let choices = [{ id: "", label: "Auto" }]
        for (let i = 0; i < availablePlayers.length; ++i) {
            let player = availablePlayers[i]
            choices.push({ id: player, label: friendlyPlayerName(player) })
        }
        return choices
    }
    readonly property string selectedPlayerLabel: selectedPlayer === ""
        ? "Auto" : friendlyPlayerName(selectedPlayer)

    function friendlyPlayerName(player) {
        let base = (player || "").split(".")[0]
        let knownNames = {
            spotify: "Spotify",
            firefox: "Firefox",
            chromium: "Chromium",
            chrome: "Chrome",
            brave: "Brave",
            vlc: "VLC",
            mpv: "MPV"
        }
        let lower = base.toLowerCase()
        if (knownNames[lower]) return knownNames[lower]
        return base === "" ? "Auto" : base.charAt(0).toUpperCase() + base.slice(1)
    }

    function playerCommand(arguments) {
        let command = ["playerctl"]
        if (selectedPlayer !== "") command.push("--player", selectedPlayer)
        return command.concat(arguments)
    }

    function selectPlayer(player) {
        if (!themeRoot.isPrimaryPanel(hostWindow)) {
            themeRoot.selectPlayer(player)
            sourceMenuOpen = false
            return
        }
        selectedPlayer = player
        sourceMenuOpen = false
        playerSourceFile.setText(player)
        trackPosition = 0
        refreshPlayerState()
        refreshPlayerPosition()
    }

    function refreshPlayerState() {
        if (!mprisMeta.running) mprisMeta.running = true
        if (!mprisStatus.running) mprisStatus.running = true
    }

    function refreshPlayerPosition() {
        if (!mprisPos.running) mprisPos.running = true
    }

    // Функция форматирования времени
    function formatTime(usec) {
        if (!usec || isNaN(usec) || usec <= 0) return "0:00"
        let secs = Math.floor(usec / 1000000)
        let m = Math.floor(secs / 60)
        let s = secs % 60
        return m + ":" + (s < 10 ? "0" : "") + s
    }

    FileView {
        id: playerSourceFile
        path: Quickshell.shellPath("player-source.txt")
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }

    Process {
        id: mprisPlayers
        command: ["playerctl", "-l"]
        stdout: StdioCollector {
            onStreamFinished: {
                let players = []
                let seen = ({})
                let lines = this.text.trim().split("\n")
                for (let i = 0; i < lines.length; ++i) {
                    let player = lines[i].trim()
                    if (player !== "" && !seen[player]) {
                        seen[player] = true
                        players.push(player)
                    }
                }
                playerWidget.availablePlayers = players
            }
        }
    }

    // 1. Метаданные (текст + обложка)
    Process {
        id: mprisMeta
        command: playerWidget.playerCommand(["metadata", "--format", "{{title}}|||{{artist}}|||{{album}}|||{{mpris:artUrl}}|||{{mpris:length}}"])
        stdout: StdioCollector {
            onStreamFinished: {
                let out = this.text.trim()
                if (out === "") {
                    playerWidget.trackTitle = "Тишина"
                    playerWidget.trackArtist = ""
                    playerWidget.trackAlbum = ""
                    playerWidget.trackArt = ""
                    playerWidget.trackLength = 0
                    return
                }
                let parts = out.split("|||")
                if (parts.length >= 5) {
                    playerWidget.trackTitle = parts[0] || "Неизвестно"
                    playerWidget.trackArtist = parts[1] || ""
                    playerWidget.trackAlbum = parts[2] || ""
                    playerWidget.trackArt = parts[3] || ""
                    playerWidget.trackLength = parseFloat(parts[4]) || 0
                }
            }
        }
    }

    // 2. Независимо получаем статус (Играет/Пауза)
    Process {
        id: mprisStatus
        command: playerWidget.playerCommand(["status"])
        stdout: StdioCollector {
            onStreamFinished: playerWidget.trackStatus = this.text.trim() || "Stopped"
        }
    }

    // 3. Независимо получаем текущую позицию
    Process {
        id: mprisPos
        command: playerWidget.playerCommand(["position"])
        stdout: StdioCollector {
            onStreamFinished: playerWidget.trackPosition = (parseFloat(this.text.trim()) * 1000000) || 0
        }
    }

    // Процесс для отправки команд (пауза, переключение, перемотка)
    Process {
        id: mprisCmd
        onRunningChanged: {
            if (!running) {
                playerWidget.refreshPlayerState()
                playerWidget.refreshPlayerPosition()
            }
        }
    }

    // Название и статус не требуют опроса несколько раз за кадр.
    Timer {
        interval: 1000
        running: themeRoot.primaryPanel === hostWindow || expanded
        repeat: true
        triggeredOnStart: true
        onTriggered: playerWidget.refreshPlayerState()
    }

    Timer {
        interval: 3000
        running: themeRoot.primaryPanel === hostWindow || expanded
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!mprisPlayers.running) mprisPlayers.running = true
    }

    // Позиция нужна часто только пока раскрыт играющий плеер.
    Timer {
        interval: 500
        running: playerWidget.expanded && playerWidget.trackStatus === "Playing"
        repeat: true
        triggeredOnStart: true
        onTriggered: playerWidget.refreshPlayerPosition()
    }

    onExpandedChanged: {
        if (expanded) refreshPlayerPosition()
        else {
            sourceMenuOpen = false
            syncFromRoot()
        }
    }
    onTargetHeightChanged: hostWindow.reservePlayerHeight(targetHeight)
    Component.onCompleted: {
        selectedPlayer = playerSourceFile.text().trim()
        hostWindow.reservePlayerHeight(targetHeight)
        syncFromRoot()
    }

    width: expanded ? 360 : 32
    height: targetHeight
    radius: expanded ? 24 : 16
    readonly property bool usesPanelGlass: themeRoot.panelBlurEnabled
    color: usesPanelGlass ? (expanded ? themeRoot.panelGlassColor : themeRoot.compactIslandGlassColor)
        : (expanded && !themeRoot.panelAccentBackground ? "#0a0a0a" : themeRoot.panelSurfaceColor)
    clip: true

    anchors.top: centerIsland.top
    anchors.right: centerIsland.left
    anchors.rightMargin: 6

    Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

    Rectangle {
        width: 32; height: 32; radius: 16; color: "transparent"
        anchors.top: parent.top; anchors.right: parent.right
        opacity: playerWidget.expanded ? 0 : 1
        Image {
            anchors.centerIn: parent
            width: 26; height: 26
            source: Quickshell.shellPath(playerWidget.usesPanelGlass
                ? "assets/music-glyph.png" : "assets/music.png")
            sourceSize.width: 26; sourceSize.height: 26
            smooth: true
            opacity: playerWidget.showCompactArtwork && compactArtwork.status === Image.Ready ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }
        ClippingRectangle {
            anchors.centerIn: parent
            width: 24; height: 24; radius: 12
            color: "#161616"
            opacity: playerWidget.showCompactArtwork && compactArtwork.status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 140 } }

            Image {
                id: compactArtwork
                anchors.fill: parent
                source: playerWidget.trackArt
                sourceSize.width: 48; sourceSize.height: 48
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
            }
        }
        MouseArea {
            cursorShape: Qt.PointingHandCursor
            anchors.fill: parent
            enabled: !playerWidget.expanded
            onClicked: {
                playerCloseDelay.stop()
                centerIsland.expanded = false
                settingsPanel.isOpen = false
                playerWidget.expanded = true
            }
        }
    }

    HoverHandler {
        id: playerHoverHandler
        cursorShape: Qt.ArrowCursor
        onHoveredChanged: {
            if (hovered && playerWidget.expanded) {
                playerCloseDelay.stop()
            } else if (!hovered && playerWidget.expanded) {
                playerCloseDelay.restart()
            }
        }
    }

    Timer {
        id: playerCloseDelay
        interval: 120
        onTriggered: {
            if (!playerHoverHandler.hovered)
                playerWidget.expanded = false
        }
    }

    Item {
        anchors.fill: parent
        opacity: playerWidget.expanded ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 180 } }

        Row {
            anchors.fill: parent; anchors.margins: 16; spacing: 16

            ClippingRectangle {
                width: 128; height: 128; radius: 12
                color: playerWidget.usesPanelGlass ? themeRoot.panelCardColor : "#1c1c1c"
                Image {
                    anchors.fill: parent
                    source: playerWidget.trackArt
                    sourceSize.width: 256
                    sourceSize.height: 256
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }
            }

            Column {
                width: parent.width - 128 - 16; height: parent.height; spacing: 4

                Text { text: playerWidget.trackTitle; color: "#ffffff"; font.bold: true; font.family: "SF Pro Rounded"; font.pixelSize: 16; elide: Text.ElideRight; width: parent.width }
                Text { text: playerWidget.trackArtist; color: "#aaaaaa"; font.family: "SF Pro Rounded"; font.pixelSize: 14; elide: Text.ElideRight; width: parent.width }
                Item {
                    width: parent.width; height: 15

                    Text {
                        anchors { left: parent.left; right: playerSourceLabel.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: playerWidget.trackAlbum
                        color: "#666666"; font.family: "SF Pro Rounded"; font.pixelSize: 12
                        elide: Text.ElideRight
                    }

                    Text {
                        id: playerSourceLabel
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: playerWidget.selectedPlayerLabel + (playerWidget.sourceMenuOpen ? "  ⌃" : "  ⌄")
                        color: playerWidget.sourceMenuOpen ? "#888888" : themeRoot.accentColor
                        font.family: "SF Pro Rounded"; font.bold: true; font.pixelSize: 12

                        Behavior on color { ColorAnimation { duration: 140 } }

                        MouseArea {
                            cursorShape: Qt.PointingHandCursor
                            anchors.fill: parent
                            anchors.margins: -5
                            onClicked: playerWidget.sourceMenuOpen = !playerWidget.sourceMenuOpen
                        }
                    }
                }

                Item { height: 2; width: 1 }

                Row {
                    width: parent.width; spacing: 8

                    // Исправлен вызов функции formatTime с префиксом
                    Text { text: playerWidget.formatTime(playerWidget.trackPosition); color: "#aaaaaa"; font.family: "SF Pro Rounded"; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }

                    Rectangle {
                        width: parent.width - 64; height: 6; radius: 3; color: "#333333"
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            width: playerWidget.trackLength > 0 ? (playerWidget.trackPosition / playerWidget.trackLength) * parent.width : 0
                            height: 6; radius: 3; color: "#aaaaaa"
                        }
                        MouseArea {
                            cursorShape: Qt.PointingHandCursor
                            anchors.fill: parent
                            onClicked: (mouse) => {
                                if (playerWidget.trackLength > 0) {
                                    let targetSec = (mouse.x / width) * (playerWidget.trackLength / 1000000)
                                    mprisCmd.command = playerWidget.playerCommand(["position", targetSec.toString()])
                                    mprisCmd.running = true
                                }
                            }
                        }
                    }

                    // Исправлен вызов функции formatTime с префиксом
                    Text { text: playerWidget.formatTime(playerWidget.trackLength); color: "#aaaaaa"; font.family: "SF Pro Rounded"; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
                }

                Item { height: 0; width: 1 }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 24
                    Item {
                        width: 40; height: 40
                        Canvas {
                            anchors.centerIn: parent
                            width: 14; height: 14
                            property color glyphColor: previousTrackMouse.containsMouse ? "#ffffff" : "#777777"
                            onGlyphColorChanged: requestPaint()
                            Behavior on glyphColor { ColorAnimation { duration: 160 } }
                            onPaint: {
                                let ctx = getContext("2d")
                                ctx.reset()
                                ctx.fillStyle = glyphColor.toString()
                                ctx.beginPath()
                                ctx.roundedRect(1, 2, 3, 10, 1.5, 1.5)
                                ctx.fill()
                                ctx.beginPath()
                                ctx.moveTo(4, 7)
                                ctx.lineTo(12, 2)
                                ctx.lineTo(12, 12)
                                ctx.closePath()
                                ctx.fill()
                            }
                        }
                        MouseArea { id: previousTrackMouse; cursorShape: Qt.PointingHandCursor; anchors.fill: parent; hoverEnabled: true; onClicked: { mprisCmd.command = playerWidget.playerCommand(["previous"]); mprisCmd.running = true } }
                    }
                    Rectangle {
                        width: 36; height: 36; radius: 18
                        color: playerWidget.usesPanelGlass ? themeRoot.panelCardColor : "#222222"
                        anchors.verticalCenter: parent.verticalCenter
                        Canvas {
                            anchors.centerIn: parent
                            width: 14; height: 14
                            property bool playing: playerWidget.trackStatus === "Playing"
                            onPlayingChanged: requestPaint()
                            onPaint: {
                                let ctx = getContext("2d")
                                ctx.reset()
                                ctx.fillStyle = "#ffffff"

                                if (playing) {
                                    ctx.beginPath()
                                    ctx.roundedRect(2, 1, 4, 12, 2, 2)
                                    ctx.roundedRect(8, 1, 4, 12, 2, 2)
                                    ctx.fill()
                                } else {
                                    ctx.beginPath()
                                    ctx.moveTo(3, 1)
                                    ctx.lineTo(12, 7)
                                    ctx.lineTo(3, 13)
                                    ctx.closePath()
                                    ctx.fill()
                                }
                            }
                        }
                        MouseArea { cursorShape: Qt.PointingHandCursor; anchors.fill: parent; onClicked: { mprisCmd.command = playerWidget.playerCommand(["play-pause"]); mprisCmd.running = true } }
                    }
                    Item {
                        width: 40; height: 40
                        Canvas {
                            anchors.centerIn: parent
                            width: 14; height: 14
                            property color glyphColor: nextTrackMouse.containsMouse ? "#ffffff" : "#777777"
                            onGlyphColorChanged: requestPaint()
                            Behavior on glyphColor { ColorAnimation { duration: 160 } }
                            onPaint: {
                                let ctx = getContext("2d")
                                ctx.reset()
                                ctx.fillStyle = glyphColor.toString()
                                ctx.beginPath()
                                ctx.moveTo(2, 2)
                                ctx.lineTo(10, 7)
                                ctx.lineTo(2, 12)
                                ctx.closePath()
                                ctx.fill()
                                ctx.beginPath()
                                ctx.roundedRect(10, 2, 3, 10, 1.5, 1.5)
                                ctx.fill()
                            }
                        }
                        MouseArea { id: nextTrackMouse; cursorShape: Qt.PointingHandCursor; anchors.fill: parent; hoverEnabled: true; onClicked: { mprisCmd.command = playerWidget.playerCommand(["next"]); mprisCmd.running = true } }
                    }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            visible: playerWidget.sourceMenuOpen
            z: 10
            onClicked: playerWidget.sourceMenuOpen = false
        }

        Rectangle {
            id: playerSourceMenu
            readonly property int openHeight: Math.min(124, playerWidget.playerChoices.length * 28 + 8)
            anchors { top: parent.top; right: parent.right; topMargin: 32; rightMargin: 8 }
            width: 205
            height: playerWidget.sourceMenuOpen ? openHeight : 0
            radius: 18
            color: "#050505"
            border.width: 1
            border.color: "#202020"
            opacity: playerWidget.sourceMenuOpen ? 1 : 0
            visible: height > 0
            clip: true
            z: 11

            Behavior on height {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on opacity { NumberAnimation { duration: 140 } }

            ListView {
                anchors.fill: parent
                anchors.margins: 4
                model: playerWidget.playerChoices
                spacing: 2
                interactive: count > 4
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 26
                    radius: 12
                    color: sourceMouse.containsMouse ? "#111111" : "transparent"
                    opacity: playerWidget.sourceMenuOpen ? 1 : 0
                    transform: Translate {
                        y: playerWidget.sourceMenuOpen ? 0 : -4
                        Behavior on y {
                            NumberAnimation {
                                duration: 180 + Math.min(3, index) * 25
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 140 + Math.min(3, index) * 25
                            easing.type: Easing.OutCubic
                        }
                    }

                    Text {
                        anchors { left: parent.left; right: sourceIndicator.left; leftMargin: 10; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: parent.modelData.label
                        color: parent.modelData.id === playerWidget.selectedPlayer ? "#ffffff" : "#777777"
                        font.family: "SF Pro Rounded"
                        font.bold: parent.modelData.id === playerWidget.selectedPlayer
                        font.pixelSize: 12
                        elide: Text.ElideRight

                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    Rectangle {
                        id: sourceIndicator
                        anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                        width: 6; height: 6; radius: 3
                        color: themeRoot.accentColor
                        visible: parent.modelData.id === playerWidget.selectedPlayer
                    }

                    MouseArea {
                        cursorShape: Qt.PointingHandCursor
                        id: sourceMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: playerWidget.selectPlayer(parent.modelData.id)
                    }
                }
            }
        }
    }
}
