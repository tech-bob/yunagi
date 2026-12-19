import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

// The robot of Yunagi's bar in Plasma's panel: grey, yellow from 70 % and red from 90 % of
// the most used limit. Reads what yunagi-ai-usage writes: the AI account's agents in
// /home/delat, your own (Grok Bot) in ~/.local/state. Colours from the KDE colour scheme.
PlasmoidItem {
    id: root

    property var shared: null
    property var own: null
    property real now: Date.now()
    readonly property var agents: {
        const a = shared ? shared.agents || [] : [];
        return a.concat((own ? own.agents || [] : []).filter(o => !a.some(b => b.id === o.id)));
    }
    readonly property real worst: Math.max(0, ...agents.map(a => peak(a)))
    readonly property color warn: Kirigami.Theme.neutralTextColor
    readonly property color bad: Kirigami.Theme.negativeTextColor
    readonly property color tint: worst >= 0.9 ? bad : worst >= 0.7 ? warn : Kirigami.Theme.textColor
    readonly property string mono: Kirigami.Theme.fixedWidthFont.family

    readonly property string readCmd: "sh -c 'cat /home/delat/ai-usage.json 2>/dev/null; echo; echo @@@; "
        + "cat \"${XDG_STATE_HOME:-$HOME/.local/state}/yunagi/ai-usage.json\" 2>/dev/null'"

    function peak(a) {
        return Math.max(0, ...(a.limits || []).map(l => l.used));
    }
    function color(u) {
        return u >= 0.9 ? bad : u >= 0.7 ? warn : Kirigami.Theme.highlightColor;
    }
    function until(iso) {
        const s = (new Date(iso).getTime() - now) / 1000;
        if (!(s > 0)) return "now";
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
        return h >= 24 ? Math.floor(h / 24) + "d " + h % 24 + "h" : h ? h + "h " + m + "m" : m + "m";
    }
    // Share of the window already gone; use above it is ahead of pace
    function gone(l) {
        if (!l.windowMins || !l.resetsAt) return 0;
        const left = (new Date(l.resetsAt).getTime() - now) / 60000;
        return Math.min(1, Math.max(0, 1 - left / l.windowMins));
    }
    function parse(t) {
        try { return JSON.parse(t); } catch (e) { return null; }
    }
    function refresh() {
        now = Date.now();
        exec.connectSource(readCmd);
    }

    toolTipMainText: "AI usage"
    toolTipSubText: agents.length ? agents.map(a => a.name + " " + Math.round(peak(a) * 100) + "%").join("  ·  ")
                                  : "No usage yet"

    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source !== root.readCmd) return;
            const parts = (data.stdout || "").split("\n@@@\n");
            root.shared = root.parse(parts[0]);
            root.own = root.parse(parts[1] || "");
        }
    }
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    onExpandedChanged: if (expanded) refresh()

    compactRepresentation: MouseArea {
        Layout.minimumWidth: height
        onClicked: root.expanded = !root.expanded

        Image {
            anchors.centerIn: parent
            width: Math.round(Math.min(parent.width, parent.height) * 0.6)
            height: width
            sourceSize: Qt.size(width, height)
            source: "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
                + '<g fill="' + root.tint + '" fill-rule="evenodd"><circle cx="12" cy="2.6" r="1.8"/><rect x="11.2" y="3.5" width="1.6" height="3"/>'
                + '<path d="M6 6.5h12a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3v-8a3 3 0 0 1 3-3z'
                + 'M8.8 10.2a2 2 0 1 0 .01 0zM15.2 10.2a2 2 0 1 0 .01 0zM8.5 16h7v1.8h-7z"/>'
                + '<rect x=".8" y="11" width="1.6" height="4.5" rx=".6"/><rect x="21.6" y="11" width="1.6" height="4.5" rx=".6"/></g></svg>')
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        Layout.minimumWidth: Kirigami.Units.gridUnit * 20
        spacing: Kirigami.Units.largeSpacing

        Text {
            text: "AI USAGE"
            color: Kirigami.Theme.textColor
            font.family: root.mono
            font.pixelSize: 15
            font.weight: Font.Bold
            font.letterSpacing: 1
        }
        Text {
            visible: !root.agents.length
            text: "No usage yet: set up Usage in the AI menu."
            color: Kirigami.Theme.disabledTextColor
            font.family: root.mono
            font.pixelSize: 13
        }

        Repeater {
            model: root.agents

            ColumnLayout {
                id: agent
                required property var modelData
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                RowLayout {
                    Text {
                        Layout.fillWidth: true
                        text: agent.modelData.name
                        color: Kirigami.Theme.textColor
                        font.family: root.mono
                        font.pixelSize: 15
                        font.weight: Font.Bold
                    }
                    Text {
                        text: agent.modelData.stale ? "not updated" : agent.modelData.plan || ""
                        color: agent.modelData.stale ? root.warn : Kirigami.Theme.disabledTextColor
                        font.family: root.mono
                        font.pixelSize: 13
                        font.capitalization: agent.modelData.stale ? Font.MixedCase : Font.Capitalize
                    }
                }

                Repeater {
                    model: agent.modelData.limits || []

                    ColumnLayout {
                        id: lim
                        required property var modelData
                        readonly property real used: Math.max(0, Math.min(1, modelData.used))
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Text {
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 4.5
                                text: lim.modelData.label
                                color: Kirigami.Theme.disabledTextColor
                                font.family: root.mono
                                font.pixelSize: 13
                            }
                            // Bar of use; the thin mark is where use would be at an even pace
                            Rectangle {
                                Layout.fillWidth: true
                                height: 6
                                color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
                                Rectangle {
                                    width: parent.width * lim.used
                                    height: parent.height
                                    color: root.color(lim.used)
                                }
                                Rectangle {
                                    visible: lim.modelData.windowMins > 0
                                    x: parent.width * root.gone(lim.modelData) - 1
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 2
                                    height: 12
                                    color: Kirigami.Theme.textColor
                                    opacity: 0.6
                                }
                            }
                            Text {
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
                                horizontalAlignment: Text.AlignRight
                                text: Math.round(lim.used * 100) + "%"
                                color: root.color(lim.used)
                                font.family: root.mono
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }
                        }
                        Text {
                            Layout.leftMargin: Kirigami.Units.gridUnit * 4.5 + Kirigami.Units.smallSpacing
                            text: "resets in " + root.until(lim.modelData.resetsAt) + "  ·  "
                                + Qt.formatDateTime(new Date(lim.modelData.resetsAt), "ddd HH:mm")
                                + (lim.used > root.gone(lim.modelData) + 0.05 ? "  ·  ahead" : "")
                            color: Kirigami.Theme.disabledTextColor
                            font.family: root.mono
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }

        PlasmaComponents.Button {
            Layout.alignment: Qt.AlignRight
            text: "AI menu"
            icon.name: "utilities-terminal"
            onClicked: {
                root.expanded = false;
                exec.connectSource("setsid -f kitty --class yunagi-ai -o confirm_os_window_close=0 -e /usr/local/bin/yunagi-ai menu");
            }
        }
    }
}
