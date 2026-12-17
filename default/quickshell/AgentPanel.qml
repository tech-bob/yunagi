import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// The agents panel under the robot: Claude Code, Codex and Grok CLI in the AI account.
// Install, sign in (open the link, type the code) and start them, with their usage.
// Grok Bot, the admin's own app, only with its usage.
// yunagi-ai does the work as the AI account (sudo -n, /etc/sudoers.d/yunagi-ai).
PanelWindow {
    id: win

    signal closeRequested()

    readonly property string helper: "/usr/local/bin/yunagi-ai"
    readonly property var names: ({ claude: "Claude Code", codex: "Codex", grok: "Grok CLI", grokbot: "Grok Bot" })
    property var status: ({})            // yunagi-ai status
    property var agents: ({})            // yunagi-ai agents
    property string busy: ""             // the agent being installed
    property string signing: ""          // the agent being signed in
    property string signUrl: ""
    property string signCode: ""
    property bool signAsk: false
    // The start button's word, new each time the panel opens (one per agent)
    readonly property var startWords: ["Summon", "Wake up", "Let's cook", "Unleash", "Prompt away", "Boot up",
                                       "Go wild", "Rise", "Ship it", "Make magic", "Spin up", "Let it rip"]
    property var startWord: ({})
    function pickWords() {
        const w = startWords.slice().sort(() => Math.random() - 0.5);
        startWord = { claude: w[0], codex: w[1], grok: w[2] };
    }
    property string signError: ""
    readonly property string account: status.self ? "" : (status.account || "")
    readonly property bool ready: account !== "" && !!status.direct

    function refresh() {
        if (!statusProc.running) statusProc.running = true;
    }
    function install(k) {
        busy = k;
        installProc.command = [helper, "install", k];
        installProc.running = true;
    }
    function signIn(k) {
        if (loginProc.running) loginProc.signal(15);
        signing = k;
        signUrl = signCode = signError = "";
        signAsk = false;
        loginProc.command = [helper, "login", k];
        loginProc.running = true;
    }
    function sendCode(code) {
        if (loginProc.running && code.trim() !== "") loginProc.write(code.trim() + "\n");
    }
    function start(k) {
        Quickshell.execDetached([helper, "start", k]);
        closeRequested();
    }

    onVisibleChanged: if (visible) { AiUsage.now = Date.now(); pickWords(); refresh(); }

    Process {
        id: statusProc
        command: [win.helper, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { win.status = JSON.parse(text); } catch (e) { win.status = {}; }
                if (win.ready && !agentsProc.running) agentsProc.running = true;
            }
        }
    }
    Process {
        id: agentsProc
        command: [win.helper, "agents"]
        stdout: StdioCollector {
            onStreamFinished: { try { win.agents = JSON.parse(text); } catch (e) {} }
        }
    }
    Process {
        id: installProc
        onExited: { win.busy = ""; win.refresh(); }
    }
    Process {
        id: loginProc
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let m;
                try { m = JSON.parse(line); } catch (e) { return; }
                if (m.url && !win.signUrl) win.signUrl = m.url;
                if (m.code) win.signCode = m.code;
                if (m.ask) win.signAsk = true;
                if (m.error) win.signError = m.error;
                if (m.done) {
                    win.signing = "";
                    Quickshell.execDetached([win.helper, "usage"]);
                    win.refresh();
                }
            }
        }
        onExited: code => { if (code !== 0 && win.signing && !win.signError) win.signError = "The sign-in stopped"; }
    }

    implicitWidth: 420
    implicitHeight: col.implicitHeight + 32
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    focusable: true
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.layer: WlrLayer.Overlay

    // Top right, under the robot, as the other panels of the bar's right side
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
        Keys.onEscapePressed: win.closeRequested()
    }

    Column {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16
        spacing: 12

        PanelHeader {
            iconSource: AiUsage.robot
            title: "Agents"
            centered: true
            mood: win.account === "" ? "NO AI ACCOUNT" : !win.status.direct ? "NEEDS ONE MORE STEP" : "RUNNING AS " + win.account.toUpperCase()
            hasSwitch: false
        }

        Divider {}

        // No AI account yet, or the sudo rule missing: one row that leads there
        Rectangle {
            visible: !win.ready && win.status.account !== undefined
            width: parent.width
            height: 40
            radius: 0
            color: setupMouse.containsMouse ? Colors.surfaceContainerHighest : "transparent"
            border.color: Colors.primary
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: win.account === "" ? "󰀄  Set up the AI account" : "󰌋  Let the panel run the agents"
                color: Colors.text
                font.family: Colors.mono
                font.pixelSize: 13
                font.weight: Font.Bold
            }
            MouseArea {
                id: setupMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    win.closeRequested();
                    if (win.account === "")
                        Quickshell.execDetached(["qs", "ipc", "call", "settings", "page", "ai"]);
                    else
                        Quickshell.execDetached(["kitty", "--class", "bar-tui", "-o", "confirm_os_window_close=0", "-e", win.helper, "do", "direct"]);
                }
            }
        }

        Repeater {
            model: (win.ready ? ["claude", "codex", "grok"] : [])
                .concat(AiUsage.agents.some(a => a.id === "grokbot") ? ["grokbot"] : [])

            Column {
                id: agentCol
                required property string modelData
                readonly property var st: win.agents[modelData] || {}
                readonly property bool signingThis: win.signing === modelData
                readonly property bool usageOnly: modelData === "grokbot"
                // Its usage from yunagi-ai-usage, when signed in
                readonly property var usage: AiUsage.agents.find(a => a.id === modelData) || null
                width: col.width
                spacing: 8

                Item {
                    width: parent.width
                    height: 32

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        // The agent's logo (agents/*.svg); single-colour ones take the text colour
                        Image {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 20
                            height: 20
                            sourceSize: Qt.size(40, 40)
                            source: iconFile.loaded
                                ? "data:image/svg+xml;utf8," + encodeURIComponent(iconFile.text().replace(/currentColor/g, Colors.text))
                                : ""
                            FileView {
                                id: iconFile
                                path: Qt.resolvedUrl("agents/" + (agentCol.usageOnly ? "grok" : agentCol.modelData) + ".svg").toString().replace("file://", "")
                                blockLoading: true
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.names[agentCol.modelData]
                            color: Colors.text
                            font.family: Colors.mono
                            font.pixelSize: 15
                            font.weight: Font.Bold
                        }
                        Text {
                            anchors.baseline: parent.children[1].baseline
                            visible: !!agentCol.usage
                            text: agentCol.usage ? (agentCol.usage.stale ? "not updated" : agentCol.usage.plan || "") : ""
                            color: agentCol.usage && agentCol.usage.stale ? "#e0af68" : Colors.textDim
                            font.family: Colors.mono
                            font.pixelSize: 11
                            font.capitalization: Font.Capitalize
                        }
                    }

                    // Install → Sign in → Start
                    Rectangle {
                        visible: !agentCol.usageOnly
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: actText.implicitWidth + 28
                        height: 30
                        radius: 0
                        readonly property string act: win.busy === agentCol.modelData ? "busy"
                            : !agentCol.st.installed ? "install" : !agentCol.st.signedIn ? "signin" : "start"
                        color: actMouse.containsMouse ? Colors.surfaceContainerHighest : "transparent"
                        border.color: act === "start" ? Colors.primary : Colors.outlineVariant
                        border.width: 1

                        Text {
                            id: actText
                            anchors.centerIn: parent
                            text: parent.act === "busy" ? "Installing…"
                                : parent.act === "install" ? "󰇚  Install"
                                : parent.act === "signin" ? (agentCol.signingThis ? "Signing in…" : "󰍂  Sign in")
                                : "\uf04b  " + (win.startWord[agentCol.modelData] || "Start")
                            color: parent.act === "start" ? Colors.primary : Colors.text
                            font.family: Colors.mono
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            id: actMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: parent.act !== "busy" && win.busy === ""
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const a = parent.act, k = agentCol.modelData;
                                if (a === "install") win.install(k);
                                else if (a === "signin") win.signIn(k);
                                else if (a === "start") win.start(k);
                            }
                        }
                    }
                }

                // Usage under the agent: a thin bar per window, how much is used and when it resets
                Repeater {
                    model: (agentCol.usageOnly || agentCol.st.signedIn) && !agentCol.signingThis && agentCol.usage ? agentCol.usage.limits || [] : []

                    Item {
                        required property var modelData
                        width: agentCol.width
                        height: 16

                        Text {
                            id: limLabel
                            width: 62
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            color: Colors.textDim
                            font.family: Colors.mono
                            font.pixelSize: 11
                        }
                        Rectangle {
                            id: track
                            anchors.left: limLabel.right
                            anchors.right: limPct.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            height: 4
                            radius: Colors.r(2)
                            color: Colors.surfaceContainerHighest
                            Rectangle {
                                width: parent.width * Math.min(1, modelData.used)
                                height: parent.height
                                radius: parent.radius
                                color: AiUsage.color(modelData.used)
                            }
                            // Where the window's time is: use past it is ahead of pace
                            Rectangle {
                                x: parent.width * AiUsage.gone(modelData) - 1
                                anchors.verticalCenter: parent.verticalCenter
                                width: 2
                                height: 8
                                color: Colors.textDim
                            }
                        }
                        Text {
                            id: limPct
                            anchors.right: limReset.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 34
                            horizontalAlignment: Text.AlignRight
                            text: Math.round(modelData.used * 100) + "%"
                            color: AiUsage.color(modelData.used)
                            font.family: Colors.mono
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }
                        Text {
                            id: limReset
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 56
                            horizontalAlignment: Text.AlignRight
                            text: AiUsage.until(modelData.resetsAt)
                            color: Colors.textDim
                            font.family: Colors.mono
                            font.pixelSize: 11
                        }
                    }
                }

                // Sign-in: open the page, then the code it shows (or the code to type there)
                Column {
                    visible: agentCol.signingThis
                    width: parent.width
                    spacing: 6

                    Rectangle {
                        visible: win.signUrl !== ""
                        width: parent.width
                        height: 32
                        radius: 0
                        color: openMouse.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainer
                        Text {
                            anchors.centerIn: parent
                            text: "󰖟  Open the sign-in page"
                            color: Colors.text
                            font.family: Colors.mono
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            id: openMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Qt.openUrlExternally(win.signUrl)
                        }
                    }

                    Text {
                        visible: win.signCode !== ""
                        width: parent.width
                        text: "Type this code on the page:  " + win.signCode
                        color: Colors.primary
                        font.family: Colors.mono
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        wrapMode: Text.Wrap
                    }

                    Rectangle {
                        visible: win.signAsk
                        width: parent.width
                        height: 34
                        radius: 0
                        color: Colors.surfaceContainer
                        Text {
                            anchors.left: codeInput.left
                            anchors.verticalCenter: parent.verticalCenter
                            visible: codeInput.text === ""
                            text: "Paste the code from the page, then Enter"
                            color: Colors.textDim
                            font.family: Colors.mono
                            font.pixelSize: 12
                        }
                        TextInput {
                            id: codeInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Colors.text
                            font.family: Colors.mono
                            font.pixelSize: 12
                            clip: true
                            onVisibleChanged: if (visible) forceActiveFocus()
                            Keys.onReturnPressed: { win.sendCode(text); text = ""; }
                            Keys.onEnterPressed: { win.sendCode(text); text = ""; }
                            Keys.onEscapePressed: win.closeRequested()
                        }
                    }

                    Text {
                        visible: win.signUrl === "" && win.signError === ""
                        text: "Starting the sign-in…"
                        color: Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 12
                    }
                    Text {
                        visible: win.signError !== ""
                        width: parent.width
                        text: win.signError
                        color: "#f7768e"
                        font.family: Colors.mono
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                }
            }
        }

    }
}
