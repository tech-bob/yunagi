import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

// Dictation (yunagi-dictation) in Plasma's panel: the microphone is green while it listens,
// yellow while it writes and grey otherwise. The popup and Alt+Space use the same toggle.
// Alt+Space is yunagi-dictation.desktop's, not the widget's: Plasma opens a widget's popup on
// its shortcut. The text goes to the clipboard (wtype cannot paste in KWin).
PlasmoidItem {
    id: root

    // idle, recording or transcribing, written by Voxtype's daemon
    property string vstate: ""
    property string lang: ""
    readonly property bool listening: vstate === "recording"
    readonly property bool writing: vstate === "transcribing"
    readonly property color tint: listening ? Kirigami.Theme.positiveTextColor
                                : writing ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
    readonly property string mono: Kirigami.Theme.fixedWidthFont.family

    // read instead of cat: one process a refresh, not two
    readonly property string stateCmd: "sh -c 'read -r s 2>/dev/null < \"$XDG_RUNTIME_DIR/voxtype/state\"; echo \"$s\"'"
    readonly property string langCmd: "sh -c '$HOME/.local/bin/yunagi-dictation lang'"
    readonly property string toggleCmd: "sh -c '$HOME/.local/bin/yunagi-dictation toggle'"
    property bool pending: false

    function run(args) {
        exec.connectSource("sh -c '$HOME/.local/bin/yunagi-dictation " + args + "'");
    }
    function setLang(l) {
        lang = l;
        run("lang " + l);
    }

    toolTipMainText: "Dictation"
    toolTipSubText: listening ? "Listening: Alt+Space to stop" : writing ? "Writing…" : "Alt+Space to talk"

    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source === root.stateCmd) root.vstate = (data.stdout || "").trim();
            else if (source === root.langCmd) root.lang = (data.stdout || "").trim();
            else if (source === root.toggleCmd) {
                root.pending = false;
                connectSource(root.stateCmd);
            }
        }
    }
    Timer {
        interval: root.expanded || root.listening || root.writing ? 150 : 500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: exec.connectSource(root.stateCmd)
    }
    onExpandedChanged: if (expanded) {
        exec.connectSource(stateCmd);
        exec.connectSource(langCmd);
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: height
        onClicked: root.expanded = !root.expanded

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.round(Math.min(parent.width, parent.height) * 0.6)
            height: width
            source: "audio-input-microphone-symbolic"
            isMask: true
            color: root.tint
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        spacing: Kirigami.Units.largeSpacing

        RowLayout {
            Text {
                Layout.fillWidth: true
                text: "DICTATION"
                color: Kirigami.Theme.textColor
                font.family: root.mono
                font.pixelSize: 15
                font.weight: Font.Bold
                font.letterSpacing: 1
            }
            Text {
                text: root.listening ? "LISTENING" : root.writing ? "WRITING" : "ALT+SPACE TO TALK"
                color: root.listening || root.writing ? root.tint : Kirigami.Theme.disabledTextColor
                font.family: root.mono
                font.pixelSize: 12
            }
        }

        PlasmaComponents.Button {
            Layout.fillWidth: true
            text: root.writing ? "Transcribing…" : root.listening ? "Stop dictation" : "Start dictation"
            enabled: !root.pending && !root.writing
            onClicked: {
                root.pending = true;
                exec.connectSource(root.toggleCmd);
            }
        }

        Text {
            text: "LANGUAGE"
            color: Kirigami.Theme.disabledTextColor
            font.family: root.mono
            font.pixelSize: 12
        }
        RowLayout {
            Layout.fillWidth: true
            enabled: !root.pending && !root.listening && !root.writing
            PlasmaComponents.Button {
                Layout.fillWidth: true
                text: "Svenska · KB-Whisper"
                checked: root.lang === "sv"
                onClicked: root.setLang("sv")
            }
            PlasmaComponents.Button {
                Layout.fillWidth: true
                text: "English · Whisper turbo"
                checked: root.lang === "en"
                onClicked: root.setLang("en")
            }
        }

        Text {
            Layout.fillWidth: true
            text: "Alt+Space starts and stops. The text goes to the clipboard: paste it with Ctrl+V. "
                + "Speech is turned into text on this computer."
            color: Kirigami.Theme.disabledTextColor
            font.family: root.mono
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }
    }
}
