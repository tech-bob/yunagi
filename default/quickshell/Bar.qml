import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

Scope {
    id: root

    property string activePanel: ""
    property var trayItem: null
    property real trayX: 0

    function closeAll() {
        activePanel = "";
    }

    // Panels the menu opens sit in the middle of the screen
    property bool panelCentered: false

    function showPanel(panel, screen, centered) {
        closeAll();
        panelCentered = !!centered;
        if (!popupTarget.select(screen))
            return;
        activePanel = panel;
    }

    function togglePanel(panel, screen, centered) {
        if (activePanel === panel)
            closeAll();
        else
            showPanel(panel, screen, centered);
    }

    function toggleRecording(screen) {
        if (capture.recording)
            capture.stop();
        else
            togglePanel("record", screen);
    }

    IpcHandler {
        target: "aiusage"
        function toggle(): void { root.togglePanel("ai"); }
    }

    readonly property var marks: ["diamant", "labyrint"]
    property int markIdx: 0
    property bool stayAwake: false
    // The dictation microphone on the right of the bar, before the tray, folded out with the arrow
    property bool dictShown: false
    property bool night: false
    property bool dnd: false

    function nightToggle() {
        night = !night;
        // Night temperature from hyprsunset.conf (set in the settings menu)
        Quickshell.execDetached(["sh", "-c", night
            ? 't=$(grep -o "temperature = [0-9]*" "$HOME/.config/hypr/hyprsunset.conf" | grep -o "[0-9][0-9]*$" | sort -n | head -1); hyprctl hyprsunset temperature "${t:-2750}"'
            : "hyprctl hyprsunset temperature 6000"]);
    }

    // hyprsunset switches profiles on its own (07:00), so poll the state
    Process {
        id: nightPoll
        command: ["hyprctl", "hyprsunset", "temperature"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.night = parseInt(text) < 6000
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: nightPoll.running = true
    }

    IpcHandler {
        target: "night"
        function toggle(): void {
            root.nightToggle();
        }
    }

    IpcHandler {
        target: "record"
        function toggle(): void {
            root.toggleRecording();
        }
        // Sent by yunagi-screenrecord.
        function started(): void {
            capture.started();
        }
        function stopped(): void {
            capture.recording = false;
        }
    }

    ScreenTarget { id: popupTarget }
    readonly property var popScreen: popupTarget.screen
    onPopScreenChanged: if (!popScreen) closeAll()

    function classIcon(cls) {
        if (!cls)
            return "";
        const e = DesktopEntries.heuristicLookup(cls);
        const p = Quickshell.iconPath(e && e.icon ? e.icon : cls, true);
        return p || Quickshell.iconPath("application-x-executable", true);
    }

    function wsById(id) {
        const vals = Hyprland.workspaces.values;
        for (let i = 0; i < vals.length; i++) {
            if (vals[i].id === id)
                return vals[i];
        }
        return null;
    }

    IpcHandler {
        target: "network"
        function toggle(): void {
            root.togglePanel("network");
        }
        function speedtest(): void {
            root.showPanel("network");
            network.speedStart();
        }
        function center(): void {
            root.togglePanel("network", null, true);
        }
    }

    IpcHandler {
        target: "audio"
        function toggle(): void {
            root.togglePanel("audio");
        }
        function center(): void {
            root.togglePanel("audio", null, true);
        }
    }

    IpcHandler {
        target: "weather"
        function toggle(): void {
            root.togglePanel("weather");
        }
    }

    IpcHandler {
        target: "reminder"
        function toggle(): void {
            root.togglePanel("reminder");
        }
    }

    // The clock app: qs ipc call clock toggle
    IpcHandler {
        target: "clockapp"
        function toggle(): void {
            root.togglePanel("reminder");
        }
    }

    IpcHandler {
        target: "battery"
        function toggle(): void {
            root.togglePanel("battery");
        }
    }

    IpcHandler {
        target: "display"
        function toggle(): void {
            if (root.activePanel === "display") {
                displays.cycle();
                return;
            }
            root.showPanel("display");
        }
    }

    IpcHandler {
        target: "brightness"
        function up(): void {
            if (brightness.hasBacklight && brightness.backlightPct + 2 >= 100)
                root.maxSound();
            brightness.key(true);
        }
        function down(): void {
            brightness.key(false);
        }
        function toggle(): void {
            root.togglePanel("brightness");
        }
        function center(): void {
            root.togglePanel("brightness", null, true);
        }
    }

    // The volume key: wpctl says nothing at 100 %, so the key comes here to sound at the top
    IpcHandler {
        target: "volume"
        function up(): void {
            if (audio.volPct + 2 >= 100)
                root.maxSound();
            if (audio.volPct >= 100)
                osd.volume(audio.volPct, audio.volMuted);
            else
                Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", "2%+"]);
        }
    }

    // A sound when volume or brightness reaches the top, at most about twice a second
    function maxSound() {
        if (maxSoundGap.running)
            return;
        maxSoundGap.start();
        Sounds.play("top");
    }
    Timer {
        id: maxSoundGap
        interval: 450
    }

    IpcHandler {
        target: "bt"
        function toggle(): void {
            root.togglePanel("bt");
        }
        function center(): void {
            root.togglePanel("bt", null, true);
        }
        function show(): void {
            root.showPanel("bt");
        }
        function hide(): void {
            if (root.activePanel === "bt")
                root.closeAll();
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bar
            required property var modelData
            screen: modelData

            IdleInhibitor {
                window: bar
                enabled: root.stayAwake
            }

            anchors {
                top: true
                left: true
                right: true
            }
            implicitHeight: Colors.barHeight
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                radius: 0
                color: Qt.alpha(Colors.surfaceContainerHigh, Colors.barAlpha)
            }

            Item {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 12

                Row {
                    id: leftRow
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    // Yunagi mark: left click opens the Yunagi menu, right click cycles the mark candidates
                    Mark {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        height: 18
                        sourceSize: Qt.size(36, 36)
                        name: root.marks[root.markIdx]

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton)
                                    root.markIdx = (root.markIdx + 1) % root.marks.length;
                                else
                                    Quickshell.execDetached(["qs", "ipc", "call", "settings", "toggle"]);
                            }
                        }
                    }

                    Repeater {
                        model: {
                            const ids = [1, 2, 3, 4, 5];
                            const vals = Hyprland.workspaces.values;
                            for (let i = 0; i < vals.length; i++)
                                if (vals[i].id > 0 && !ids.includes(vals[i].id))
                                    ids.push(vals[i].id);
                            return ids.sort((a, b) => a - b);
                        }

                        Item {
                            required property int modelData
                            readonly property int wsId: modelData
                            readonly property var ws: root.wsById(wsId)
                            readonly property bool focused: ws ? ws.focused : false
                            readonly property bool used: ws ? ws.toplevels.values.length > 0 : false

                            height: Colors.barHeight
                            width: 16

                            Text {
                                anchors.centerIn: parent
                                visible: !focused
                                text: wsId
                                color: used ? Colors.text : Colors.textDim
                                opacity: used ? 1 : 0.4
                                font.family: Colors.mono
                                font.pixelSize: 12
                                font.weight: used ? Font.Bold : Font.Normal
                            }

                            // Windows open: a short line in the accent colour under the number
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 2
                                visible: used && !focused
                                width: 10
                                height: 2
                                color: Colors.primary
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                visible: focused
                                width: 9
                                height: 9
                                radius: 0
                                color: Colors.text
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (ws)
                                        ws.activate();
                                    else
                                        Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsId + " })");
                                }
                            }
                        }
                    }
                }

                // Hidden toggles left of the clock: shown on hover, active ones always
                Item {
                    id: togArea
                    anchors.right: clockText.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: togRow.implicitWidth + 16
                    height: parent.height

                    HoverHandler {
                        id: togHover
                    }

                    Row {
                        id: togRow
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12

                        Repeater {
                            model: [
                                { id: "rec", icon: "󰻂", tip: "Screen recording" },
                                { id: "night", icon: "󰖔", tip: "Night light" },
                                { id: "dnd", icon: "󰂛", tip: "Silence notifications" },
                                { id: "eyes", icon: "\u{f0208}", tip: "Eye breaks: 20 seconds far away every 20 minutes" },
                                { id: "remind", icon: "󰀠", tip: "Clock: timer, stopwatch, reminders" },
                                // Next to the clock
                                { id: "awake", icon: "󰅶", tip: "Stay awake" }
                            ]

                            Text {
                                id: togIcon
                                required property var modelData
                                readonly property bool active: modelData.id === "rec" ? capture.recording || root.activePanel === "record"
                                    : modelData.id === "awake" ? root.stayAwake
                                    : modelData.id === "night" ? root.night
                                    : modelData.id === "dnd" ? root.dnd
                                    : modelData.id === "eyes" ? eyes.enabled
                                    : reminders.barText !== "" || root.activePanel === "reminder"
                                // Hidden ones are not clickable: shown on hover, or while on
                                readonly property bool shown: active || togHover.hovered
                                anchors.verticalCenter: parent.verticalCenter
                                opacity: shown ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 150 } }
                                text: modelData.id === "rec" && capture.recording
                                    ? "󰻂 " + Math.floor(capture.recSecs / 60) + ":" + String(capture.recSecs % 60).padStart(2, "0")
                                    : modelData.id === "remind" && reminders.barText !== "" ? "󰀠 " + reminders.barText
                                    : modelData.icon
                                color: modelData.id === "rec" && capture.recording ? "#f7768e" : (active ? Colors.primary : Colors.textDim)
                                font.family: Colors.mono
                                font.pixelSize: 14
                                font.weight: Font.Bold

                                PopupWindow {
                                    visible: togMouse.containsMouse && togIcon.shown
                                    anchor.item: togIcon
                                    anchor.edges: Edges.Bottom
                                    anchor.gravity: Edges.Bottom
                                    implicitWidth: tipText.implicitWidth + 32
                                    implicitHeight: tipText.implicitHeight + 20 + 12
                                    color: "transparent"
                                    mask: Region {}

                                    // Top 12 px stay empty so the cursor does not cover the text
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: parent.height - 12
                                        radius: 0
                                        color: Qt.alpha(Colors.surface, 0.96)
                                        border.color: Colors.primary
                                        border.width: 1

                                        Text {
                                            id: tipText
                                            anchors.centerIn: parent
                                            text: togIcon.modelData.id === "rec" && capture.recording ? "Stop recording"
                                                : togIcon.modelData.id === "eyes" && eyes.enabled
                                                    ? (eyes.paused ? "Eye break: paused" : "Eye break in " + eyes.minutesLeft + " min")
                                                : togIcon.modelData.tip
                                            color: Colors.text
                                            font.family: Colors.mono
                                            font.pixelSize: 15
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                }

                                MouseArea {
                                    id: togMouse
                                    anchors.fill: parent
                                    enabled: togIcon.shown
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const id = parent.modelData.id;
                                        if (id === "awake")
                                            root.stayAwake = !root.stayAwake;
                                        else if (id === "night")
                                            root.nightToggle();
                                        else if (id === "dnd")
                                            root.dnd = !root.dnd;
                                        else if (id === "eyes")
                                            eyes.toggle();
                                        else if (id === "rec")
                                            root.toggleRecording(bar.screen);
                                        else
                                            root.togglePanel("reminder", bar.screen);
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    id: clockText
                    anchors.centerIn: parent
                    text: Qt.formatDateTime(clock.date, "hh:mm AP")
                    color: Colors.text
                    font.family: Colors.mono
                    font.pixelSize: 13
                    font.weight: Font.DemiBold

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePanel("calendar", bar.screen)
                    }
                }

                // The weather by the clock: icon and temperature, a click opens the forecast
                Text {
                    visible: weather.ready
                    anchors.left: clockText.right
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: weather.ready ? weather.icon(weather.data.current.weather_code, weather.data.current.is_day) + " " + weather.deg(weather.temp) : ""
                    color: root.activePanel === "weather" ? Colors.primary : Colors.textDim
                    font.family: Colors.mono
                    font.pixelSize: 13
                    font.weight: Font.DemiBold

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePanel("weather", bar.screen)
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    // Dictation: hidden until the arrow folds it out
                    Text {
                        visible: root.dictShown
                        text: "󰍬"
                        color: root.activePanel === "dictation" ? Colors.primary : Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePanel("dictation", bar.screen)
                        }
                    }

                    Text {
                        text: root.dictShown ? "󰅂" : "󰅁"
                        color: Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.dictShown = !root.dictShown;
                                if (!root.dictShown && root.activePanel === "dictation")
                                    root.closeAll();
                            }
                        }
                    }

                    Repeater {
                        model: SystemTray.items

                        IconImage {
                            id: trayIcon
                            required property var modelData
                            implicitSize: 15
                            source: modelData.icon
                            anchors.verticalCenter: parent.verticalCenter

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    const it = trayIcon.modelData;
                                    if (mouse.button === Qt.MiddleButton)
                                        it.secondaryActivate();
                                    else if (mouse.button === Qt.RightButton || it.onlyMenu) {
                                        if (it.hasMenu) {
                                            root.trayItem = it;
                                            root.trayX = trayIcon.mapToItem(null, trayIcon.width / 2, 0).x;
                                            root.togglePanel("tray", bar.screen);
                                        } else {
                                            // No menu to read (Wine draws its own): the item shows it
                                            const p = trayIcon.mapToItem(null, 0, trayIcon.height);
                                            it.display(bar, p.x, p.y + 8);
                                        }
                                    } else
                                        it.activate();
                                }
                            }
                        }
                    }

                    // The agents panel; the robot's colour shows the most used plan limit
                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 15
                        height: 15
                        sourceSize: Qt.size(48, 48)
                        source: AiUsage.robot
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePanel("ai", bar.screen)
                        }
                    }

                    Text {
                        text: {
                            let icon = "󰤫";
                            if (network.wiredDev && network.wiredDev.connected)
                                icon = "󰈀";
                            else if (!Networking.wifiEnabled)
                                icon = "󰤮";
                            else if (network.wifiActive)
                                icon = network.wifiIcon(network.wifiActive.signalStrength);
                            // Only the signal, and a shield while a VPN is up; names are in the panel
                            return network.vpnUp ? icon + "  󰦝" : icon;
                        }
                        color: root.activePanel === "network" ? Colors.primary : Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePanel("network", bar.screen)
                        }
                    }

                    Text {
                        visible: bluetooth.available || bluetooth.hasReceivers
                        text: {
                            const a = Bluetooth.defaultAdapter;
                            if (!bluetooth.available)
                                return [bluetooth.receivers.length > 0 ? "󰍽" : "", bluetooth.headsets.length > 0 ? "󰋋" : ""].filter(x => x).join(" ");
                            if (!a || !a.enabled)
                                return "󰂲";
                            return "󰂯";
                        }
                        color: root.activePanel === "bt" ? Colors.primary : Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePanel("bt", bar.screen)
                        }
                    }

                    Text {
                        text: {
                            if (audio.volMuted)
                                return "󰝟 muted";
                            const icon = audio.volPct < 34 ? "󰕿" : (audio.volPct < 67 ? "󰖀" : "󰕾");
                            return icon + " " + audio.volPct + "%";
                        }
                        color: root.activePanel === "audio" ? Colors.primary : Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    audio.toggleMute();
                                    return;
                                }
                                root.togglePanel("audio", bar.screen);
                            }
                            onWheel: wheel => audio.setVol(audio.volPct / 100 + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))
                        }
                    }

                    Text {
                        text: "󰍹"
                        color: root.activePanel === "brightness" ? Colors.primary : Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePanel("brightness", bar.screen)
                            onWheel: wheel => brightness.step(bar.screen.name, wheel.angleDelta.y > 0)
                        }
                    }

                    Text {
                        visible: battery.hasBat
                        text: {
                            let icon = "󰁹";
                            if (battery.batCharging && !battery.batFull)
                                icon = "󰂄";
                            else if (battery.batPct <= 20)
                                icon = "󰁻";
                            else if (battery.batPct <= 40)
                                icon = "󰁾";
                            else if (battery.batPct <= 70)
                                icon = "󰂀";
                            if (battery.batFull)
                                return icon;
                            return icon + " " + battery.batPct + "%";
                        }
                        // Grey as the other icons; red only when low
                        color: (battery.batPct < 20 && !battery.batCharging && !battery.batFull) ? "#f7768e"
                            : root.activePanel === "battery" ? Colors.primary : Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePanel("battery", bar.screen)
                        }
                    }
                }
            }

            SystemClock {
                id: clock
                precision: SystemClock.Minutes
            }
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData
            visible: root.activePanel !== ""
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            margins {
                top: Colors.barHeight
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: root.closeAll()
            }
        }
    }

    NetworkPanel {
        id: network
        open: root.activePanel === "network"
        screen: root.popScreen
        onCloseRequested: root.closeAll()
        centered: root.panelCentered
    }

    BluetoothPanel {
        id: bluetooth
        open: root.activePanel === "bt"
        screen: root.popScreen
        onCloseRequested: root.closeAll()
        centered: root.panelCentered
    }

    TrayMenu {
        open: root.activePanel === "tray"
        screen: root.popScreen
        item: root.trayItem
        anchorX: root.trayX
        onCloseRequested: root.closeAll()
    }

    AudioPanel {
        id: audio
        open: root.activePanel === "audio"
        screen: root.popScreen
        onCloseRequested: root.closeAll()
        centered: root.panelCentered
        onAdjusted: osd.volume(audio.volPct, audio.volMuted)
    }

    WeatherPanel {
        id: weather
        open: root.activePanel === "weather"
        screen: root.popScreen
        onCloseRequested: root.closeAll()
    }

    ClockPanel {
        id: reminders
        open: root.activePanel === "reminder"
        screen: root.popScreen
        onCloseRequested: root.closeAll()
    }

    BatteryPanel {
        id: battery
        open: root.activePanel === "battery"
        screen: root.popScreen
        onCloseRequested: root.closeAll()
    }

    CapturePanel {
        id: capture
        captureOpen: root.activePanel === "capture"
        recordOpen: root.activePanel === "record"
        screen: root.popScreen
        onCloseRequested: root.closeAll()
    }

    // Notifications.qml owns the server and popups; the bar controls Do Not Disturb.
    EyeBreak {
        id: eyes
        dnd: root.dnd
    }

    Notifications {
        dnd: root.dnd
        mainScreen: brightness.mainName
    }

    AgentPanel {
        visible: root.activePanel === "ai"
        screen: root.popScreen
        onCloseRequested: root.closeAll()
    }

    Calendar {
        visible: root.activePanel === "calendar"
        screen: root.popScreen
        onCloseRequested: root.closeAll()
    }

    Displays {
        id: displays
        visible: root.activePanel === "display"
        screen: root.popScreen
        onCloseRequested: root.closeAll()
    }

    Brightness {
        id: brightness
        open: root.activePanel === "brightness"
        screen: root.popScreen
        onCloseRequested: root.closeAll()
        centered: root.panelCentered
        onAdjusted: pct => osd.brightness(pct)
    }

    Dictation {
        open: root.activePanel === "dictation"
        screen: root.popScreen
        audio: audio
        onCloseRequested: root.closeAll()
    }

    Osd {
        id: osd
    }
}
