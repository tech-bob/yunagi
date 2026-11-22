import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// Screenshots and screen recording: the capture panel and the recording picker.
Scope {
    id: root

    property bool captureOpen: false
    property bool recordOpen: false
    property var screen: null
    signal closeRequested()
    onRecordOpenChanged: if (recordOpen) recPickSel = 0

    property bool recording: false
    property int recSecs: 0
    property string recAudio: "none"
    // Whole screen or an area picked with slurp; Tab or ← → switches
    property bool recRegion: false
    property int recPickSel: 0
    readonly property var recPicks: [
        { label: "With no audio", audio: "none" },
        { label: "With desktop audio", audio: "desktop" },
        { label: "With desktop + microphone audio", audio: "mic" }
    ]

    function recPick(i) {
        recAudio = recPicks[i].audio;
        recStart(recRegion);
    }

    function started() {
        recSecs = 0;
        recording = true;
    }

    function stop() {
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/yunagi-screenrecord", "--stop"]);
    }

    function capRun(args) {
        closeRequested();
        Quickshell.execDetached(args);
    }

    function recStart(region) {
        const a = [Quickshell.env("HOME") + "/.local/bin/yunagi-screenrecord"];
        if (region)
            a.push("--region");
        if (root.recAudio !== "none")
            a.push("--desktop");
        if (root.recAudio === "mic")
            a.push("--mic");
        root.capRun(a);
    }

    // Startup check only; yunagi-screenrecord reports start and stop over IPC.
    Process {
        running: true
        command: ["pgrep", "-f", "^gpu-screen-recorder"]
        onExited: code => root.recording = code === 0
    }

    Timer {
        interval: 1000
        running: root.recording
        repeat: true
        onTriggered: root.recSecs++
    }

    // Screen recording picker (Omarchy style)
    PanelWindow {
        visible: root.recordOpen
        implicitWidth: 420
        implicitHeight: recCol.implicitHeight + 32
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        screen: root.screen

        // Under the clock, as the reminders
        anchors.top: true
        margins.top: Colors.panelTop

        PanelBackground {}

        Column {
            id: recCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 4
            focus: root.recordOpen
            Keys.onUpPressed: root.recPickSel = (root.recPickSel + root.recPicks.length - 1) % root.recPicks.length
            Keys.onDownPressed: root.recPickSel = (root.recPickSel + 1) % root.recPicks.length
            Keys.onReturnPressed: root.recPick(root.recPickSel)
            Keys.onEnterPressed: root.recPick(root.recPickSel)
            Keys.onEscapePressed: root.closeRequested()
            Keys.onTabPressed: root.recRegion = !root.recRegion
            Keys.onLeftPressed: root.recRegion = false
            Keys.onRightPressed: root.recRegion = true

            PanelHeader {
                icon: "󰻂"
                title: "Screen recording"
                mood: "LIGHTS, CAMERA"
                hasSwitch: false
            }

            Item { width: 1; height: 6 }

            Row {
                width: parent.width
                spacing: 6
                bottomPadding: 8

                Repeater {
                    model: [{ icon: "󰍹", label: "Whole screen", region: false }, { icon: "󰩭", label: "Area", region: true }]

                    Rectangle {
                        required property var modelData
                        readonly property bool on: root.recRegion === modelData.region
                        width: (recCol.width - 6) / 2
                        height: 34
                        radius: 0
                        color: on ? Colors.surfaceContainerHighest : (areaMouse.containsMouse ? Colors.surfaceContainerHigh : "transparent")
                        border.color: on ? Colors.primary : Colors.outlineVariant
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon + "  " + modelData.label
                            color: parent.on ? Colors.text : Colors.textDim
                            font.family: Colors.mono
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: areaMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.recRegion = modelData.region
                        }
                    }
                }
            }

            Repeater {
                model: root.recPicks

                Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool sel: root.recPickSel === index
                    width: recCol.width
                    height: 34
                    color: sel ? Colors.surfaceContainerHighest : Qt.alpha(Colors.surfaceContainerHighest, 0)
                    Behavior on color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        text: "󰕧  " + parent.modelData.label
                        color: parent.sel ? Colors.primary : Colors.text
                        font.family: Colors.mono
                        font.pixelSize: 14
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // Select only on real pointer movement, not when the menu appears under a still pointer
                        property point last: Qt.point(-1, -1)
                        onExited: last = Qt.point(-1, -1)
                        onPositionChanged: mouse => {
                            const p = mapToGlobal(mouse.x, mouse.y);
                            if (last.x >= 0 && (p.x !== last.x || p.y !== last.y)) root.recPickSel = parent.index;
                            last = p;
                        }
                        onClicked: root.recPick(parent.index)
                    }
                }
            }
        }
    }

    PanelWindow {
        visible: root.captureOpen
        implicitWidth: 380
        implicitHeight: capCol.implicitHeight + 20
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        focusable: true
        WlrLayershell.keyboardFocus: root.captureOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.layer: WlrLayer.Overlay
        screen: root.screen

        anchors {
            top: true
        }
        margins {
            top: Colors.panelTop
        }

        PanelBackground {}

        // Esc closes it, as a click beside it does
        Item {
            focus: root.captureOpen
            Keys.onEscapePressed: root.closeRequested()
        }

        Column {
            id: capCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 8

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "capture"
                color: Colors.primary
                font.family: Colors.mono
                font.pixelSize: 17
                font.weight: Font.DemiBold
            }

            Text {
                text: "SCREENSHOT"
                color: Colors.tertiary
                font.family: Colors.mono
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            Row {
                width: parent.width
                spacing: 6

                CapButton {
                    width: (parent.width - 6) / 2
                    label: "󰍹  screen"
                    onClicked: root.capRun(["sh", "-c", "sleep 0.3; $HOME/.local/bin/yunagi-screenshot output"])
                }
                CapButton {
                    width: (parent.width - 6) / 2
                    label: "󰩭  region"
                    onClicked: root.capRun([Quickshell.env("HOME") + "/.local/bin/yunagi-screenshot", "region"])
                }
            }

            Text {
                text: "RECORD"
                color: Colors.tertiary
                font.family: Colors.mono
                font.pixelSize: 13
                font.weight: Font.Bold
            }

            Row {
                width: parent.width
                spacing: 6

                Repeater {
                    model: [
                        { label: "󰝟  none", value: "none" },
                        { label: "󰕾  audio", value: "desktop" },
                        { label: "󰍬  audio+mic", value: "mic" }
                    ]

                    CapButton {
                        required property var modelData
                        width: (parent.width - 12) / 3
                        label: modelData.label
                        on: root.recAudio === modelData.value
                        onClicked: root.recAudio = modelData.value
                    }
                }
            }

            Row {
                width: parent.width
                spacing: 6

                CapButton {
                    width: (parent.width - 6) / 2
                    label: "󰻂  screen"
                    onClicked: root.recStart(false)
                }
                CapButton {
                    width: (parent.width - 6) / 2
                    label: "󰻂  region"
                    onClicked: root.recStart(true)
                }
            }
        }
    }
}
