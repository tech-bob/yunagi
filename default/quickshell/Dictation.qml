import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import QtQuick

// Dictation (Voxtype, yunagi-dictation): the glow along the bottom of the screen while
// it listens or writes, and the panel the bar's microphone opens.
Scope {
    id: root

    property bool open: false
    property var screen: null
    // The audio panel: its microphone list
    property var audio: null
    signal closeRequested()

    // idle, recording or transcribing, written by Voxtype's daemon
    readonly property string vstate: stateFile.text().trim()
    readonly property bool listening: vstate === "recording"
    readonly property bool writing: vstate === "transcribing"

    FileView {
        id: stateFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/voxtype/state"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }
    // The file is there only once the daemon has started: look again now and then
    Timer {
        interval: 3000
        running: !stateFile.loaded
        repeat: true
        onTriggered: stateFile.reload()
    }

    property string lang: ""
    Process {
        id: langProc
        command: ["sh", "-c", "$HOME/.local/bin/yunagi-dictation lang"]
        running: root.open
        stdout: StdioCollector {
            onStreamFinished: root.lang = text.trim()
        }
    }

    function setLang(l) {
        lang = l;
        Quickshell.execDetached(["sh", "-c", "$HOME/.local/bin/yunagi-dictation lang " + l]);
    }

    // --- The glow ---------------------------------------------------------------

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: glowWin
            required property var modelData
            screen: modelData
            visible: root.listening || root.writing || glow.opacity > 0
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "yunagi-dictation"
            // Clicks go through to the windows below
            mask: Region {}
            implicitHeight: 120

            anchors {
                bottom: true
                left: true
                right: true
            }

            Item {
                id: glow
                anchors.fill: parent
                opacity: root.listening || root.writing ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 250 } }

                // Listening: the accent; writing: the second colour, breathing faster
                readonly property color tint: root.writing ? Colors.tertiary : Colors.primary
                property real pulse: 0.6

                SequentialAnimation on pulse {
                    running: glow.opacity > 0
                    loops: Animation.Infinite
                    NumberAnimation { to: 1; duration: root.writing ? 450 : 900; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.6; duration: root.writing ? 450 : 900; easing.type: Easing.InOutSine }
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 0.7; color: Qt.alpha(glow.tint, 0.12 * glow.pulse) }
                        GradientStop { position: 1; color: Qt.alpha(glow.tint, 0.45 * glow.pulse) }
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 2
                    color: glow.tint
                    opacity: glow.pulse
                }
            }
        }
    }

    // --- The panel ----------------------------------------------------------------

    PanelWindow {
        visible: root.open
        implicitWidth: 380
        implicitHeight: col.implicitHeight + 32
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        focusable: true
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.layer: WlrLayer.Overlay
        screen: root.screen

        anchors {
            top: true
            right: true
        }
        margins {
            top: Colors.panelTop
            right: 10
        }

        PanelBackground {}

        Item {
            focus: true
            Keys.onEscapePressed: root.closeRequested()
        }

        Column {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 12

            PanelHeader {
                icon: "󰍬"
                title: "Dictation"
                mood: root.listening ? "LISTENING" : root.writing ? "WRITING" : "ALT+SPACE TO TALK"
                hasSwitch: false
            }

            Divider {}

            SectionHead {
                label: "LANGUAGE"
                value: ""
            }

            Row {
                width: parent.width
                spacing: 6

                Repeater {
                    model: [
                        { id: "sv", label: "Svenska", model: "KB-Whisper" },
                        { id: "en", label: "English", model: "Whisper turbo" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool on: root.lang === modelData.id
                        width: (col.width - 6) / 2
                        height: 54
                        radius: 0
                        color: on ? Colors.surfaceContainerHighest : (langMouse.containsMouse ? Colors.surfaceContainerHigh : "transparent")
                        border.color: on ? Colors.primary : Colors.outlineVariant
                        border.width: 1

                        Column {
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                color: parent.parent.on ? Colors.text : Colors.textDim
                                font.family: Colors.mono
                                font.pixelSize: 13
                                font.weight: Font.Bold
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.model
                                color: parent.parent.on ? Colors.primary : Colors.textDim
                                font.family: Colors.mono
                                font.pixelSize: 11
                            }
                        }

                        MouseArea {
                            id: langMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setLang(modelData.id)
                        }
                    }
                }
            }

            Divider {}

            // Voxtype records from the default input, the one picked here or in the audio panel
            SectionHead {
                label: "MICROPHONE"
                value: ""
            }

            Column {
                width: parent.width
                spacing: 2

                Repeater {
                    model: root.audio ? root.audio.mics : []

                    DevRow {
                        required property var modelData
                        icon: "󰍬"
                        label: modelData.nickname || modelData.description || modelData.name
                        active: root.audio.mic === modelData
                        onPicked: Pipewire.preferredDefaultAudioSource = modelData
                    }
                }
            }

            Text {
                width: parent.width
                text: "Speech is turned into text on this computer. Every dictation is also in the clipboard history (Super+V)."
                color: Colors.textDim
                font.family: Colors.mono
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
    }
}
