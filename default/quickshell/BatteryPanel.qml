import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland
import QtQuick

// Battery state and power profiles.
Scope {
    id: root

    property bool open: false
    property var screen: null
    signal closeRequested()

    readonly property var dev: UPower.displayDevice
    readonly property bool hasBat: dev.isLaptopBattery && dev.isPresent
    readonly property int batPct: {
        const p = dev.percentage;
        return Math.round(p <= 1 ? p * 100 : p);
    }
    readonly property bool batCharging: dev.state === UPowerDeviceState.Charging
    readonly property bool batFull: dev.state === UPowerDeviceState.FullyCharged || root.batPct >= 99
    readonly property bool batLow: batPct < 20 && !batCharging && !batFull
    readonly property color batColor: batLow ? "#f7768e" : "#9ece6a"

    // Cycle count and design capacity are not in UPower's display device: read sysfs on open
    property int cycles: -1
    property real designWh: 0

    Process {
        id: sysfs
        command: ["sh", "-c", 'b=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -1); cat "$b/cycle_count" "$b/energy_full_design" 2>/dev/null']
        running: root.open
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n");
                root.cycles = parseInt(l[0]) || -1;
                root.designWh = (parseInt(l[1]) || 0) / 1e6;
            }
        }
    }

    function duration(s) {
        if (!s || s <= 0)
            return "";
        const h = Math.floor(s / 3600);
        const m = Math.round((s % 3600) / 60);
        return h > 0 ? h + " h " + m + " min" : m + " min";
    }

    readonly property string timeText: batFull ? "Full"
        : batCharging ? (duration(dev.timeToFull) ? duration(dev.timeToFull) + " to full" : "Charging")
        : (duration(dev.timeToEmpty) ? duration(dev.timeToEmpty) + " left" : "")

    PanelWindow {
        id: batPanel
        visible: root.open
        implicitWidth: 380
        implicitHeight: batCol.implicitHeight + 32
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

        // Esc closes it, as a click beside it does
        Item {
            focus: true
            Keys.onEscapePressed: root.closeRequested()
        }

        Column {
            id: batCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 12

            // Header: icon, name, mood; the percentage large on the right
            Item {
                width: parent.width
                height: 40

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.batCharging && !root.batFull ? "󰂄"
                            : root.batPct <= 20 ? "󰁻" : root.batPct <= 40 ? "󰁾" : root.batPct <= 70 ? "󰂀" : "󰁹"
                        color: root.batColor
                        font.family: Colors.mono
                        font.pixelSize: 24
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: "Battery"
                            color: Colors.text
                            font.family: Colors.mono
                            font.pixelSize: 17
                            font.weight: Font.Bold
                        }

                        Text {
                            text: root.batFull ? "TOPPED UP"
                                : root.batCharging ? "SLURPING POWER"
                                : root.batPct > 60 ? "PLENTY LEFT"
                                : root.batPct > 30 ? "CRUISING"
                                : root.batPct > 15 ? "RUNNING LOW"
                                : "FIND A PLUG"
                            color: Colors.primary
                            font.family: Colors.mono
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            font.letterSpacing: 1.5
                        }
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.batPct + "%"
                    color: Colors.text
                    font.family: Colors.mono
                    font.pixelSize: 30
                    font.weight: Font.Bold
                }
            }

            // Charge bar
            Rectangle {
                width: parent.width
                height: 10
                color: Colors.surfaceContainerHighest

                Rectangle {
                    width: parent.width * Math.min(1, root.batPct / 100)
                    height: parent.height
                    color: root.batColor
                    Behavior on width { NumberAnimation { duration: 300 } }
                }
            }

            Item {
                width: parent.width
                height: 16

                Text {
                    anchors.left: parent.left
                    text: root.dev.energy.toFixed(1) + " / " + root.dev.energyCapacity.toFixed(1) + " Wh"
                    color: Colors.textDim
                    font.family: Colors.mono
                    font.pixelSize: 12
                }

                Text {
                    anchors.right: parent.right
                    text: root.timeText
                    color: Colors.textDim
                    font.family: Colors.mono
                    font.pixelSize: 12
                    font.weight: Font.Bold
                }
            }

            Divider {}

            // Facts in two columns
            Grid {
                width: parent.width
                columns: 2
                rowSpacing: 10

                Repeater {
                    model: [
                        { label: "POWER", value: Math.abs(root.dev.changeRate) > 0.05 ? Math.abs(root.dev.changeRate).toFixed(1) + " W" : "—" },
                        { label: "CYCLES", value: root.cycles >= 0 ? String(root.cycles) : "—" },
                        { label: "CAPACITY", value: root.dev.energyCapacity.toFixed(1) + (root.designWh > 0 ? " / " + root.designWh.toFixed(1) : "") + " Wh" },
                        { label: "HEALTH", value: root.designWh > 0 ? Math.round(100 * root.dev.energyCapacity / root.designWh) + " %" : "—" }
                    ]

                    Column {
                        required property var modelData
                        width: batCol.width / 2
                        spacing: 3

                        Text {
                            text: modelData.label
                            color: Colors.textDim
                            font.family: Colors.mono
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            font.letterSpacing: 1
                        }

                        Text {
                            text: modelData.value
                            color: Colors.text
                            font.family: Colors.mono
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            Divider {}

            SectionHead {
                label: "POWER PROFILE"
                value: ""
            }

            Row {
                width: parent.width
                spacing: 6

                Repeater {
                    model: [
                        { icon: "󰌪", label: "Saver", value: PowerProfile.PowerSaver },
                        { icon: "󰗑", label: "Balanced", value: PowerProfile.Balanced },
                        { icon: "󰓅", label: "Performance", value: PowerProfile.Performance }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool on: PowerProfiles.profile === modelData.value
                        width: (batCol.width - 12) / 3
                        height: 54
                        radius: 0
                        color: on ? Colors.surfaceContainerHighest : (profMouse.containsMouse ? Colors.surfaceContainerHigh : "transparent")
                        border.color: on ? Colors.primary : Colors.outlineVariant
                        border.width: 1

                        Column {
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.icon
                                color: parent.parent.on ? Colors.primary : Colors.textDim
                                font.family: Colors.mono
                                font.pixelSize: 18
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                color: parent.parent.on ? Colors.text : Colors.textDim
                                font.family: Colors.mono
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }
                        }

                        MouseArea {
                            id: profMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: PowerProfiles.profile = modelData.value
                        }
                    }
                }
            }
        }
    }
}
