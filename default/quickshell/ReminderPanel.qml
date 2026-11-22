import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// Reminders under the clock: text, then a time; yunagi-reminder keeps them as systemd timers.
Scope {
    id: root

    property bool open: false
    property var screen: null
    signal closeRequested()

    property var list: []
    readonly property int count: list.length
    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/yunagi-reminder"
    readonly property var minutes: [5, 10, 15, 30, 60]
    property int now: Date.now() / 1000

    function refresh() {
        if (!show.running) show.running = true;
    }

    function add(min) {
        const text = input.text.trim() || "Time is up";
        Quickshell.execDetached([helper, String(min), text]);
        input.text = "";
        later.restart();
    }

    function cancel(id) {
        Quickshell.execDetached([helper, "clear", id]);
        later.restart();
    }

    function left(at) {
        const s = Math.max(0, at - now);
        const h = Math.floor(s / 3600), m = Math.ceil((s % 3600) / 60);
        return h > 0 ? h + " h " + m + " min" : m + " min";
    }

    onOpenChanged: if (open) { refresh(); input.forceActiveFocus(); }

    Process {
        id: show
        command: [root.helper, "show"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.list = JSON.parse(text); } catch (e) { root.list = []; }
                root.now = Date.now() / 1000;
            }
        }
    }

    // After adding or cancelling, once the helper has written its file
    Timer { id: later; interval: 400; onTriggered: root.refresh() }

    // Count in the bar and time left in the panel stay current
    Timer {
        interval: root.open ? 15000 : 60000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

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

        anchors.top: true
        margins.top: Colors.panelTop

        PanelBackground {}

        Column {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 12

            PanelHeader {
                icon: "󰀠"
                title: "Reminders"
                mood: root.count === 0 ? "NOTHING PLANNED" : root.count === 1 ? "ONE COMING UP" : root.count + " COMING UP"
                hasSwitch: false
            }

            Rectangle {
                width: parent.width
                height: 38
                radius: 0
                color: Colors.surfaceContainer

                Text {
                    anchors.left: input.left
                    anchors.verticalCenter: parent.verticalCenter
                    visible: input.text === ""
                    text: "What to remember…"
                    color: Colors.textDim
                    font.family: Colors.mono
                    font.pixelSize: 13
                }

                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Colors.text
                    selectionColor: Colors.secondaryContainer
                    font.family: Colors.mono
                    font.pixelSize: 13
                    clip: true
                    Keys.onEscapePressed: root.closeRequested()
                    // Enter: in 15 minutes
                    Keys.onReturnPressed: root.add(15)
                    Keys.onEnterPressed: root.add(15)
                }
            }

            SectionHead { label: "REMIND ME IN"; value: "Enter = 15 min" }

            Row {
                width: parent.width
                spacing: 6

                Repeater {
                    model: root.minutes

                    Rectangle {
                        required property int modelData
                        width: (col.width - 6 * (root.minutes.length - 1)) / root.minutes.length
                        height: 34
                        radius: 0
                        color: minMouse.containsMouse ? Colors.surfaceContainerHighest : "transparent"
                        border.color: minMouse.containsMouse ? Colors.primary : Colors.outlineVariant
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: modelData < 60 ? modelData + " m" : modelData / 60 + " h"
                            color: minMouse.containsMouse ? Colors.text : Colors.textDim
                            font.family: Colors.mono
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: minMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.add(modelData)
                        }
                    }
                }
            }

            Divider { visible: root.count > 0 }

            Repeater {
                model: root.list

                Item {
                    required property var modelData
                    width: col.width
                    height: 28

                    Text {
                        anchors.left: parent.left
                        anchors.right: leftText.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.text
                        elide: Text.ElideRight
                        color: Colors.text
                        font.family: Colors.mono
                        font.pixelSize: 13
                    }

                    Text {
                        id: leftText
                        anchors.right: cancelText.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.left(modelData.at)
                        color: Colors.primary
                        font.family: Colors.mono
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    Text {
                        id: cancelText
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: ""
                        color: cancelHover.hovered ? "#f7768e" : Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 13
                        HoverHandler { id: cancelHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.cancel(modelData.id) }
                    }
                }
            }
        }
    }
}
