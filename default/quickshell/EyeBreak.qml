import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// Eye breaks (20-20-20): after 20 minutes at the screen, look at something far away for
// 20 seconds. Only time in use counts: it pauses after a minute without input, while a
// window is fullscreen and with do not disturb, and starts over after 5 minutes away.
// Off until turned on with the eye in the bar; the choice is kept in the state file.
Scope {
    id: root

    required property bool dnd

    readonly property int interval: 20 * 60
    readonly property int breakLength: 20
    readonly property bool enabled: file.text().trim() === "on"
    // Seconds at the screen since the last break
    property int used: 0
    property bool showing: false
    property int left: breakLength
    readonly property int minutesLeft: Math.max(1, Math.ceil((interval - used) / 60))
    readonly property bool fullscreen: Hyprland.focusedMonitor?.activeWorkspace?.hasFullscreen ?? false
    readonly property bool paused: away.isIdle || dnd || fullscreen

    function toggle() {
        file.setText(enabled ? "off\n" : "on\n");
        used = 0;
        showing = false;
    }

    function start() {
        target.select();
        left = breakLength;
        showing = true;
    }

    function finish() {
        showing = false;
        used = 0;
    }

    // Five more minutes, then the break again
    function later() {
        showing = false;
        used = interval - 5 * 60;
    }

    FileView {
        id: file
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/yunagi/eye-breaks"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    IdleMonitor {
        id: away
        timeout: 60
        respectInhibitors: false
    }

    // Five minutes away rests the eyes as well as a break does
    IdleMonitor {
        timeout: 300
        respectInhibitors: false
        onIsIdleChanged: if (isIdle) root.used = 0
    }

    Timer {
        running: root.enabled && !root.showing && !root.paused
        interval: 1000
        repeat: true
        onTriggered: {
            root.used++;
            if (root.used >= root.interval)
                root.start();
        }
    }

    Timer {
        running: root.showing
        interval: 1000
        repeat: true
        onTriggered: {
            root.left--;
            if (root.left <= 0) {
                // A soft sound says the break is over; not when it is skipped
                Quickshell.execDetached(["pw-play", Quickshell.env("HOME") + "/.local/share/yunagi/sounds/rest.oga"]);
                root.finish();
            }
        }
    }

    IpcHandler {
        target: "eyes"
        function toggle(): void { root.toggle(); }
        // A break now, to try it
        function now(): void { root.start(); }
    }

    ScreenTarget { id: target }

    PanelWindow {
        id: overlay
        visible: root.showing || fade.running
        screen: target.screen
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "yunagi-eyes"
        anchors { top: true; bottom: true; left: true; right: true }

        Item {
            id: page
            anchors.fill: parent
            opacity: root.showing ? 1 : 0
            Behavior on opacity { NumberAnimation { id: fade; duration: 400; easing.type: Easing.OutCubic } }

            // The desktop dims a little while the eyes rest
            Rectangle {
                anchors.fill: parent
                color: Qt.alpha("#000000", 0.4)
            }

            Rectangle {
                id: card
                width: 380
                height: col.implicitHeight + 56
                anchors.centerIn: parent
                color: Qt.alpha(Colors.surface, Colors.menuAlpha)
                radius: Colors.r(18)
                border.color: Colors.frame
                border.width: Colors.frameWidth
                scale: root.showing ? 1 : 0.94
                Behavior on scale { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

                Column {
                    id: col
                    x: 28
                    y: 28
                    width: parent.width - 56
                    spacing: 16

                    // The seconds left, in a ring that empties
                    Item {
                        width: 112
                        height: 112
                        anchors.horizontalCenter: parent.horizontalCenter

                        Canvas {
                            id: ring
                            anchors.fill: parent
                            property real part: root.left / root.breakLength
                            Behavior on part { NumberAnimation { duration: 1000 } }
                            onPartChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const r = width / 2 - 5;
                                ctx.lineWidth = 6;
                                ctx.lineCap = "round";
                                ctx.strokeStyle = Colors.outlineVariant;
                                ctx.beginPath();
                                ctx.arc(width / 2, height / 2, r, 0, 2 * Math.PI);
                                ctx.stroke();
                                ctx.strokeStyle = Colors.primary;
                                ctx.beginPath();
                                ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * part);
                                ctx.stroke();
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: root.left
                            color: Colors.text
                            font.family: Colors.mono
                            font.pixelSize: 36
                            font.weight: Font.Bold
                        }
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: "Look at something far away"
                        color: Colors.text
                        font.family: "Noto Sans"
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: "At least 6 metres away, until the ring is empty."
                        color: Colors.textDim
                        font.family: "Noto Sans"
                        font.pixelSize: 14
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8
                        topPadding: 4

                        Repeater {
                            model: [
                                { label: "Skip", act: () => root.finish() },
                                { label: "In 5 min", act: () => root.later() }
                            ]

                            Rectangle {
                                required property var modelData
                                width: label.implicitWidth + 32
                                height: 34
                                radius: Colors.r(17)
                                color: mouse.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
                                border.width: Colors.square ? 1 : 0
                                border.color: Colors.frame

                                Text {
                                    id: label
                                    anchors.centerIn: parent
                                    text: parent.modelData.label
                                    color: mouse.containsMouse ? Colors.text : Colors.textDim
                                    font.family: Colors.mono
                                    font.pixelSize: 13
                                }

                                MouseArea {
                                    id: mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: parent.modelData.act()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
