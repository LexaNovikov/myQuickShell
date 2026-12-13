import QtQuick
import QtQuick.Effects
import QtQuick.Controls
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.Notifications
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Quickshell.Wayland
import "theme"

Rectangle {
    id: playerWidget
    property var themeRoot: null
    property var hostWindow: null
    property var settingsPanel: null
    property var centerIsland: null
    property bool expanded: false
    readonly property int targetHeight: expanded ? 160 : 32

    readonly property MprisPlayer activePlayer: themeRoot ? themeRoot.activePlayer : null
    readonly property string trackTitle: activePlayer ? (activePlayer.trackTitle || "Неизвестно") : "Тишина"
    readonly property string trackArtist: activePlayer ? activePlayer.trackArtist : ""
    readonly property string trackAlbum: activePlayer ? activePlayer.trackAlbum : ""
    readonly property string trackArt: activePlayer ? activePlayer.trackArtUrl : ""
    readonly property real trackPosition: activePlayer ? activePlayer.position : 0
    readonly property real trackLength: activePlayer && activePlayer.lengthSupported ? activePlayer.length : 0
    readonly property bool playing: activePlayer !== null && activePlayer.isPlaying
    readonly property bool showCompactArtwork: playing && trackArt !== ""
    readonly property string selectedPlayer: themeRoot ? themeRoot.selectedPlayer : ""
    property bool sourceMenuOpen: false

    readonly property var playerChoices: {
        const choices = [{ id: "", label: "Auto" }]
        if (themeRoot) {
            for (const player of themeRoot.mediaPlayers) {
                const id = player.dbusName.slice("org.mpris.MediaPlayer2.".length)
                choices.push({ id: id, label: friendlyPlayerName(id) })
            }
        }
        return choices
    }
    readonly property string selectedPlayerLabel: friendlyPlayerName(selectedPlayer)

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

    function selectPlayer(player) {
        themeRoot.selectPlayer(player)
        sourceMenuOpen = false
    }

    function formatTime(seconds) {
        if (!Number.isFinite(seconds) || seconds <= 0) return "0:00"
        const total = Math.floor(seconds)
        const minutes = Math.floor(total / 60)
        const remainder = total % 60
        return minutes + ":" + (remainder < 10 ? "0" : "") + remainder
    }

    Timer {
        interval: 500
        running: playerWidget.expanded && playerWidget.playing
        repeat: true
        triggeredOnStart: true
        onTriggered: playerWidget.activePlayer?.positionChanged()
    }

    onExpandedChanged: if (!expanded) sourceMenuOpen = false
    onTargetHeightChanged: hostWindow.reservePlayerHeight(targetHeight)
    Component.onCompleted: hostWindow.reservePlayerHeight(targetHeight)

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

                Text { text: playerWidget.trackTitle; color: "#ffffff"; font.bold: true; font.family: ShellTheme.fontFamily; font.pixelSize: 16; elide: Text.ElideRight; width: parent.width }
                Text { text: playerWidget.trackArtist; color: "#aaaaaa"; font.family: ShellTheme.fontFamily; font.pixelSize: 14; elide: Text.ElideRight; width: parent.width }
                Item {
                    width: parent.width; height: 15

                    Text {
                        anchors { left: parent.left; right: playerSourceLabel.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: playerWidget.trackAlbum
                        color: "#666666"; font.family: ShellTheme.fontFamily; font.pixelSize: 12
                        elide: Text.ElideRight
                    }

                    Text {
                        id: playerSourceLabel
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: playerWidget.selectedPlayerLabel + (playerWidget.sourceMenuOpen ? "  ⌃" : "  ⌄")
                        color: playerWidget.sourceMenuOpen ? "#888888" : themeRoot.accentColor
                        font.family: ShellTheme.fontFamily; font.bold: true; font.pixelSize: 12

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

                    Text { text: playerWidget.formatTime(playerWidget.trackPosition); color: "#aaaaaa"; font.family: ShellTheme.fontFamily; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }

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
                                const player = playerWidget.activePlayer
                                if (player?.canSeek && player.positionSupported && playerWidget.trackLength > 0)
                                    player.position = (mouse.x / width) * playerWidget.trackLength
                            }
                        }
                    }

                    Text { text: playerWidget.formatTime(playerWidget.trackLength); color: "#aaaaaa"; font.family: ShellTheme.fontFamily; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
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
                        MouseArea { id: previousTrackMouse; cursorShape: Qt.PointingHandCursor; anchors.fill: parent; hoverEnabled: true; onClicked: if (playerWidget.activePlayer?.canGoPrevious) playerWidget.activePlayer.previous() }
                    }
                    Rectangle {
                        width: 36; height: 36; radius: 18
                        color: playerWidget.usesPanelGlass ? themeRoot.panelCardColor : "#222222"
                        anchors.verticalCenter: parent.verticalCenter
                        Canvas {
                            anchors.centerIn: parent
                            width: 14; height: 14
                            property bool playing: playerWidget.playing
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
                        MouseArea { cursorShape: Qt.PointingHandCursor; anchors.fill: parent; onClicked: if (playerWidget.activePlayer?.canTogglePlaying) playerWidget.activePlayer.togglePlaying() }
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
                        MouseArea { id: nextTrackMouse; cursorShape: Qt.PointingHandCursor; anchors.fill: parent; hoverEnabled: true; onClicked: if (playerWidget.activePlayer?.canGoNext) playerWidget.activePlayer.next() }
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
                        font.family: ShellTheme.fontFamily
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
