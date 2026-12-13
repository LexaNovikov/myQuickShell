import QtQuick
import "theme"

Item {
    id: controls
    property var themeRoot: null
    property double now: Date.now()
    readonly property int elapsedSeconds: themeRoot && themeRoot.regionRecordingStartedAt > 0
        ? Math.max(0, Math.floor((now - themeRoot.regionRecordingStartedAt) / 1000)) : 0

    width: 242
    height: 40

    function durationText() {
        const minutes = Math.floor(elapsedSeconds / 60)
        const seconds = elapsedSeconds % 60
        return String(minutes).padStart(2, "0") + ":" + String(seconds).padStart(2, "0")
    }

    Timer {
        interval: 1000
        repeat: true
        running: controls.visible
        onTriggered: controls.now = Date.now()
    }

    Row {
        anchors.fill: parent
        spacing: 10

        Rectangle {
            width: 92; height: 40; radius: 20
            color: "#241a1b"
            Row {
                anchors.centerIn: parent
                spacing: 7
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8; height: 8; radius: 4
                    color: "#b63d4a"
                    SequentialAnimation on opacity {
                        running: controls.visible
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 650 }
                        NumberAnimation { to: 1; duration: 650 }
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: controls.durationText()
                    color: "#ffffff"
                    font.family: ShellTheme.fontFamily
                    font.bold: true
                    font.pixelSize: 14
                }
            }
        }

        Rectangle {
            width: 40; height: 40; radius: 20
            color: themeRoot.regionMicEnabled ? themeRoot.accentColor : "#272727"
            opacity: themeRoot.regionMicPending ? 0.55 : 1
            RecordingGlyph {
                anchors.centerIn: parent
                kind: "mic"
                active: themeRoot.regionMicEnabled
                ink: themeRoot.regionMicEnabled ? "#06110e" : "#eeeeee"
            }
            MouseArea {
                anchors.fill: parent
                enabled: !themeRoot.regionMicPending && !themeRoot.regionRecordingStopping
                cursorShape: Qt.PointingHandCursor
                onClicked: themeRoot.setRegionAudio("mic", !themeRoot.regionMicEnabled)
            }
        }

        Rectangle {
            width: 40; height: 40; radius: 20
            color: themeRoot.regionSystemAudioEnabled ? themeRoot.accentColor : "#272727"
            opacity: themeRoot.regionSystemAudioPending ? 0.55 : 1
            RecordingGlyph {
                anchors.centerIn: parent
                kind: "speaker"
                active: themeRoot.regionSystemAudioEnabled
                ink: themeRoot.regionSystemAudioEnabled ? "#06110e" : "#eeeeee"
            }
            MouseArea {
                anchors.fill: parent
                enabled: !themeRoot.regionSystemAudioPending && !themeRoot.regionRecordingStopping
                cursorShape: Qt.PointingHandCursor
                onClicked: themeRoot.setRegionAudio("system", !themeRoot.regionSystemAudioEnabled)
            }
        }

        Rectangle {
            width: 40; height: 40; radius: 20
            color: "#d73d49"
            RecordingGlyph {
                anchors.centerIn: parent
                kind: "stop"
                ink: "#ffffff"
            }
            MouseArea {
                anchors.fill: parent
                enabled: !themeRoot.regionRecordingStopping
                cursorShape: Qt.PointingHandCursor
                onClicked: themeRoot.toggleRegionRecording()
            }
        }
    }
}
