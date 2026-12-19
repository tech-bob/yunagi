import Quickshell
import Quickshell.Io
import QtQuick

// The clock app under the alarm in the bar: timers, a stopwatch and reminders.
// Timers and reminders are systemd timers through yunagi-reminder, so they outlast the
// shell; the stopwatch lives here.
Scope {
    id: root

    property bool open: false
    property var screen: null
    signal closeRequested()

    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/yunagi-reminder"
    // "timer", "stopwatch" or "remind"
    property string tab: "timer"

    property var list: []
    readonly property var timers: list.filter(r => r.kind === "timer")
    readonly property var reminders: list.filter(r => r.kind !== "timer")
    readonly property int count: list.length
    property real now: Date.now() / 1000
    // The one that runs out first, for the bar
    readonly property var next: list.length > 0 ? list.reduce((a, b) => a.at <= b.at ? a : b) : null

    function add(args) {
        Quickshell.execDetached([helper].concat(args));
    }

    function cancel(id) {
        Quickshell.execDetached([helper, "clear", id]);
    }

    // 4:05, 1:02:03
    function hms(s) {
        s = Math.max(0, Math.round(s));
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60;
        return (h > 0 ? h + ":" + String(m).padStart(2, "0") : String(m)) + ":" + String(sec).padStart(2, "0");
    }

    function clock(at) {
        const d = new Date(at * 1000);
        return String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0");
    }

    // What the bar shows next to the alarm: the countdown, else the running stopwatch
    readonly property string barText: next ? hms(next.at - now)
        : stopwatch.running ? hms(stopwatch.elapsed / 1000) : ""

    // Watch the directory before the first read, even on a fresh install.
    Process {
        readonly property string directory: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/yunagi/reminders"
        command: ["mkdir", "-p", directory]
        running: true
        onExited: {
            // A trailing slash keeps FileView from also watching the parent state directory.
            files.path = directory + "/";
            show.running = true;
        }
    }

    FileView {
        id: files
        preload: false
        watchChanges: true
        onFileChanged: refresh.restart()
    }

    // Coalesce bursts of changes and keep a change that arrives during a read.
    Timer {
        id: refresh
        interval: 100
        onTriggered: {
            if (show.running) restart();
            else show.running = true;
        }
    }

    Process {
        id: show
        command: [root.helper, "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.now = Date.now() / 1000;
                try { root.list = JSON.parse(text); } catch (e) { root.list = []; }
            }
        }
    }

    // systemd fires the notification. The helper removes expired files on the next read.
    Timer {
        interval: 1000
        running: root.count > 0 || root.open
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.now = Date.now() / 1000;
            if (root.next && root.next.at <= root.now) refresh.restart();
        }
    }

    // The stopwatch: running time is kept as a start and what came before a pause
    QtObject {
        id: stopwatch
        property bool running: false
        property real since: 0
        property real before: 0
        property real elapsed: 0
        property var laps: []
        function toggle() {
            if (running) {
                before += Date.now() - since;
                running = false;
            } else {
                since = Date.now();
                running = true;
            }
            tick();
        }
        function lap() {
            if (running)
                laps = [elapsed].concat(laps);
        }
        function reset() {
            running = false;
            before = 0;
            elapsed = 0;
            laps = [];
        }
        function tick() {
            elapsed = before + (running ? Date.now() - since : 0);
        }
    }
    // Tenths while the panel shows them; the bar needs only whole seconds
    Timer {
        interval: root.open ? 50 : 1000
        running: stopwatch.running
        repeat: true
        onTriggered: stopwatch.tick()
    }

    function stopwatchText(ms) {
        const cs = Math.floor(ms / 100) % 10;
        return hms(Math.floor(ms / 1000)) + "." + cs;
    }

    IpcHandler {
        target: "clock"
        function timer(when: string): void { root.add(["timer", when]); }
    }

    // A button in the panel's square style
    component PanelButton: Rectangle {
        id: btn
        property string label
        property bool chosen: false
        property bool strong: false
        signal clicked()
        height: 34
        radius: 0
        color: strong ? (btnMouse.containsMouse ? Colors.primary : Colors.secondaryContainer)
             : chosen ? Colors.secondaryContainer
             : btnMouse.containsMouse ? Colors.surfaceContainerHighest : "transparent"
        border.color: strong || chosen ? Colors.primary : btnMouse.containsMouse ? Colors.primary : Colors.outlineVariant
        border.width: 1
        Text {
            anchors.centerIn: parent
            text: btn.label
            color: btn.strong && btnMouse.containsMouse ? Colors.surface : btn.chosen || btn.strong || btnMouse.containsMouse ? Colors.text : Colors.textDim
            font.family: Colors.mono
            font.pixelSize: 13
            font.weight: Font.Bold
        }
        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    // A pending timer or reminder: text, when, time left, cancel
    component Pending: Item {
        id: row
        property var item
        // Inline components cannot see the file's ids, so the panel is handed in
        property var owner
        width: parent ? parent.width : 0
        height: 28
        Text {
            anchors.left: parent.left
            anchors.right: leftText.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: row.item.text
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
            text: row.owner.clock(row.item.at) + " · " + row.owner.hms(row.item.at - row.owner.now)
            color: Colors.primary
            font.family: Colors.mono
            font.pixelSize: 12
            font.weight: Font.Bold
        }
        Text {
            id: cancelText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: row.item.kind === "timer" ? "Stop" : ""
            color: cancelHover.hovered ? "#f7768e" : Colors.textDim
            font.family: Colors.mono
            font.pixelSize: 13
            font.weight: row.item.kind === "timer" ? Font.Bold : Font.Normal
            HoverHandler { id: cancelHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: row.owner.cancel(row.item.id) }
        }
    }

    // Wheel values: the timer's minutes and seconds, a reminder's time of day
    property int timerMin: 5
    property int timerSec: 0
    property int atHour: 0
    property int atMin: 0

    function startTimer(min, sec) {
        const total = min * 60 + sec;
        if (total <= 0)
            return;
        const label = sec > 0 ? (min > 0 ? min + " min " + sec + " s" : sec + " s") : min + " min";
        add(["timer", total + "s", "Timer · " + label]);
    }

    function remindIn(min) {
        add([String(min), input.text.trim() || "Time is up"]);
        input.text = "";
    }

    function remindAt() {
        add([String(atHour).padStart(2, "0") + ":" + String(atMin).padStart(2, "0"), input.text.trim() || "Time is up"]);
        input.text = "";
    }

    onTabChanged: {
        if (tab === "remind") {
            // An hour from now, on a five
            const d = new Date(Date.now() + 3600000);
            atHour = d.getHours();
            atMin = Math.ceil(d.getMinutes() / 5) * 5 % 60;
            input.forceActiveFocus();
        }
    }

    BarPanel {
        visible: root.open
        screen: root.screen
        onCloseRequested: root.closeRequested()
        placement: BarPanel.TopCenter
        implicitWidth: 400
        implicitHeight: col.implicitHeight + 32

        Column {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 12

            PanelHeader {
                icon: "󰀠"
                title: "Clock"
                mood: root.count === 0 && !stopwatch.running ? "ALL QUIET"
                    : root.count === 0 ? "STOPWATCH RUNNING"
                    : root.count === 1 ? "ONE RUNNING" : root.count + " RUNNING"
                hasSwitch: false
            }

            // Timer | Stopwatch | Reminders
            Row {
                width: parent.width
                Repeater {
                    model: [{ id: "timer", label: "Timer" }, { id: "stopwatch", label: "Stopwatch" }, { id: "remind", label: "Reminders" }]
                    PanelButton {
                        required property var modelData
                        width: col.width / 3
                        label: modelData.label
                        chosen: root.tab === modelData.id
                        onClicked: root.tab = modelData.id
                    }
                }
            }

            // ── Timer ──
            Column {
                visible: root.tab === "timer"
                width: parent.width
                spacing: 12

                // The timer that runs out first, large, with Stop under it
                Column {
                    visible: root.timers.length > 0
                    width: parent.width
                    spacing: 10
                    readonly property var first: root.timers.length > 0 ? root.timers.reduce((a, b) => a.at <= b.at ? a : b) : null
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: parent.first ? root.hms(parent.first.at - root.now) : ""
                        color: Colors.text
                        font.family: Colors.mono
                        font.pixelSize: 40
                        font.weight: Font.Bold
                        topPadding: 4
                    }
                    PanelButton {
                        width: parent.width
                        strong: true
                        label: "Stop"
                        onClicked: if (parent.first) root.cancel(parent.first.id)
                    }
                    Divider { width: parent.width }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6
                    TimeWheel {
                        value: root.timerMin
                        highest: 180
                        suffix: "m"
                        onPicked: v => root.timerMin = v
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        horizontalAlignment: Text.AlignHCenter
                        text: ":"
                        color: Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 24
                        font.weight: Font.Bold
                    }
                    TimeWheel {
                        value: root.timerSec
                        highest: 59
                        suffix: "s"
                        onPicked: v => root.timerSec = v
                    }
                }

                PanelButton {
                    width: parent.width
                    strong: true
                    label: "Start " + root.timerMin + ":" + String(root.timerSec).padStart(2, "0")
                    onClicked: root.startTimer(root.timerMin, root.timerSec)
                }

                SectionHead { label: "QUICK"; value: "starts at once" }

                Row {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: [1, 3, 5, 10, 15, 25, 45]
                        PanelButton {
                            required property int modelData
                            width: (col.width - 6 * 6) / 7
                            label: modelData + "m"
                            onClicked: root.startTimer(modelData, 0)
                        }
                    }
                }

                Divider { visible: root.timers.length > 0; width: parent.width }
                Repeater {
                    model: root.timers
                    Pending { required property var modelData; item: modelData; owner: root }
                }
            }

            // ── Stopwatch ──
            Column {
                visible: root.tab === "stopwatch"
                width: parent.width
                spacing: 12

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.stopwatchText(stopwatch.elapsed)
                    color: stopwatch.running ? Colors.text : Colors.textDim
                    font.family: Colors.mono
                    font.pixelSize: 40
                    font.weight: Font.Bold
                    topPadding: 6
                    bottomPadding: 6
                }

                Row {
                    width: parent.width
                    spacing: 6
                    PanelButton {
                        width: (col.width - 6) / 2
                        strong: true
                        label: stopwatch.running ? "Pause" : stopwatch.elapsed > 0 ? "Go on" : "Start"
                        onClicked: stopwatch.toggle()
                    }
                    PanelButton {
                        width: (col.width - 6) / 2
                        label: stopwatch.running ? "Lap" : "Reset"
                        onClicked: stopwatch.running ? stopwatch.lap() : stopwatch.reset()
                    }
                }

                Divider { visible: stopwatch.laps.length > 0; width: parent.width }
                Repeater {
                    model: stopwatch.laps.slice(0, 8)
                    Item {
                        required property var modelData
                        required property int index
                        width: col.width
                        height: 24
                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Lap " + (stopwatch.laps.length - parent.index)
                            color: Colors.textDim
                            font.family: Colors.mono
                            font.pixelSize: 13
                        }
                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.stopwatchText(parent.modelData)
                            color: Colors.text
                            font.family: Colors.mono
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                    }
                }
            }

            // ── Reminders ──
            Column {
                visible: root.tab === "remind"
                width: parent.width
                spacing: 12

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
                        Keys.onReturnPressed: root.remindIn(15)
                        Keys.onEnterPressed: root.remindIn(15)
                    }
                }

                SectionHead { label: "REMIND ME IN"; value: "Enter = 15 min" }

                Row {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: [5, 10, 15, 30, 60]
                        PanelButton {
                            required property int modelData
                            width: (col.width - 6 * 4) / 5
                            label: modelData < 60 ? modelData + " m" : modelData / 60 + " h"
                            onClicked: root.remindIn(modelData)
                        }
                    }
                }

                SectionHead {
                    label: "OR AT"
                    value: root.atHour * 60 + root.atMin <= new Date(root.now * 1000).getHours() * 60 + new Date(root.now * 1000).getMinutes() ? "tomorrow" : "today"
                }

                Row {
                    width: parent.width
                    spacing: 6
                    TimeWheel {
                        value: root.atHour
                        highest: 23
                        onPicked: v => root.atHour = v
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        horizontalAlignment: Text.AlignHCenter
                        text: ":"
                        color: Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 24
                        font.weight: Font.Bold
                    }
                    TimeWheel {
                        value: root.atMin
                        highest: 59
                        onPicked: v => root.atMin = v
                    }
                    Item { width: 6; height: 1 }
                    PanelButton {
                        anchors.verticalCenter: parent.verticalCenter
                        width: col.width - 64 * 2 - 14 - 6 * 4
                        strong: true
                        label: "Remind at " + String(root.atHour).padStart(2, "0") + ":" + String(root.atMin).padStart(2, "0")
                        onClicked: root.remindAt()
                    }
                }

                Divider { visible: root.reminders.length > 0; width: parent.width }
                Repeater {
                    model: root.reminders
                    Pending { required property var modelData; item: modelData; owner: root }
                }
            }
        }
    }
}
