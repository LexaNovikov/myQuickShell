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
    id: controlWidget
    property var themeRoot: null
    property var hostWindow: null
    property var settingsPanel: null
    property var centerIsland: null
    property var mediaWidget: null
    property alias closeTimer: controlCloseDelay
    property alias hoverHandler: controlHoverHandler
    property alias wifiToggleReadyTimer: wifiToggleReadyDelay
    readonly property int targetHeight: settingsPanel.isOpen
        ? (settingsPanel.notificationMenuOpen ? settingsPanel.notificationMenuHeight
        : (settingsPanel.personalizationMenuOpen
            ? settingsPanel.personalizationMenuHeight
        : (settingsPanel.powerMenuOpen
            ? settingsPanel.powerMenuHeight
            : (settingsPanel.wifiMenuOpen
            ? settingsPanel.wifiMenuHeight
            : (settingsPanel.bluetoothMenuOpen
                ? settingsPanel.bluetoothMenuHeight
                : (settingsPanel.nightModeMenuOpen ? settingsPanel.nightModeMenuHeight : settingsPanel.homeMenuHeight))))))
        : 32
    width: settingsPanel.isOpen ? 408 : 32
    height: targetHeight
    radius: settingsPanel.isOpen ? 32 : 16
    readonly property bool usesPanelGlass: themeRoot.panelBlurEnabled
    color: usesPanelGlass
        ? (settingsPanel.isOpen ? themeRoot.panelGlassColor : themeRoot.compactIslandGlassColor)
        : themeRoot.panelSurfaceColor
    clip: true

    onTargetHeightChanged: hostWindow.reserveControlHeight(targetHeight)
    Component.onCompleted: hostWindow.reserveControlHeight(targetHeight)

    anchors.left: centerIsland.right
    anchors.leftMargin: 6
    anchors.top: centerIsland.top

    Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    Behavior on radius { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: 300 } }

    Image {
        x: (32 - width) / 2
        y: (32 - height) / 2
        width: controlWidget.usesPanelGlass ? 16 : 26
        height: controlWidget.usesPanelGlass ? 12 : 26
        source: Quickshell.shellPath(controlWidget.usesPanelGlass
            ? "assets/wifi-glyph-white.png" : "assets/wifi.png")
        smooth: true
        visible: !settingsPanel.batteryPresent
        opacity: settingsPanel.isOpen ? 0 : (settingsPanel.wifiEnabled ? 1 : 0.4)
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }

    Item {
        anchors { top: parent.top; left: parent.left; topMargin: 8; leftMargin: 4 }
        width: 26
        height: 16
        visible: settingsPanel.batteryPresent
        opacity: settingsPanel.isOpen ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 150 } }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: 21
            width: 3
            height: 4
            radius: 1.5
            color: themeRoot.accentColor
        }

        Rectangle {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: 22
            height: 12
            radius: 4
            color: "transparent"
            border.width: 1
            border.color: themeRoot.accentColor

            Rectangle {
                anchors { left: parent.left; leftMargin: 2; verticalCenter: parent.verticalCenter }
                width: Math.round(18 * Math.max(0, Math.min(100, settingsPanel.batteryPercent)) / 100)
                height: 8
                radius: Math.min(2.5, width / 2)
                color: settingsPanel.batteryPercent <= 20
                    && settingsPanel.batteryStatus === "discharging" ? "#ed414b" : themeRoot.accentColor
                Behavior on width { NumberAnimation { duration: 220 } }
            }
        }
    }
    MouseArea {
        cursorShape: Qt.PointingHandCursor
        anchors.fill: parent
        enabled: !settingsPanel.isOpen
        onPressed: {
            settingsPanel.wifiToggleBlocked = true
            wifiToggleReadyDelay.restart()
        }
        onClicked: {
            controlCloseDelay.stop()
            settingsPanel.wifiMenuOpen = false
            settingsPanel.bluetoothMenuOpen = false
            settingsPanel.nightModeMenuOpen = false
            settingsPanel.powerMenuOpen = false
            settingsPanel.personalizationMenuOpen = false
            centerIsland.expanded = false
            mediaWidget.expanded = false
            settingsPanel.isOpen = true
        }
    }
    HoverHandler {
        id: controlHoverHandler
        cursorShape: Qt.ArrowCursor
        onHoveredChanged: {
            if (hovered && settingsPanel.isOpen) {
                controlCloseDelay.stop()
            } else if (!hovered && settingsPanel.isOpen) {
                controlCloseDelay.restart()
            }
        }
    }

    Timer {
        id: wifiToggleReadyDelay
        interval: 400
        onTriggered: {
            if (!settingsPanel.wifiPowerHovered)
                settingsPanel.wifiToggleBlocked = false
        }
    }

    Timer {
        id: controlCloseDelay
        interval: 120
        onTriggered: {
            if (!controlHoverHandler.hovered
                    && settingsPanel.pointerHoldCount === 0
                    && !settingsPanel.controlCloseSuppressed
                    && !settingsPanel.wifiPasswordPromptOpen)
                settingsPanel.isOpen = false
        }
    }

}
