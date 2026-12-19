import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: root

    property bool open: false
    ScreenTarget { id: popupTarget }
    readonly property var screen: popupTarget.screen
    property string query: ""
    property var entries: []
    readonly property bool swedish: /^sv(?:[-_]|$)/i.test(Qt.locale().uiLanguages[0] || "")

    readonly property var shown: {
        const q = query.trim().toLowerCase();
        return q === "" ? entries : entries.filter(e => e.text.toLowerCase().includes(q));
    }

    function toggle() {
        if (open) {
            open = false;
            return;
        }
        if (!popupTarget.select())
            return;
        query = "";
        list.currentIndex = 0;
        if (!wipe.running)
            load.running = true;
        open = true;
    }

    function pick(e) {
        if (!e || wipe.running || load.running)
            return;
        open = false;
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | cliphist decode | wl-copy", "sh", e.line]);
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            root.toggle();
        }
    }

    Process {
        id: load
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.entries = text.split("\n").filter(l => l !== "").map(l => {
                    const tab = l.indexOf("\t");
                    const t = l.slice(tab + 1);
                    return { line: l, text: t, image: t.startsWith("[[ binary data") };
                });
            }
        }
    }

    Process {
        id: wipe
        command: ["cliphist", "wipe"]
        onExited: code => {
            if (code === 0) {
                root.entries = [];
                root.query = "";
            } else {
                Quickshell.execDetached(["notify-send", "-a", "Yunagi",
                    root.swedish ? "Urklippshistorik" : "Clipboard history",
                    root.swedish ? "Kunde inte rensa historiken." : "Could not clear history."]);
            }
            load.running = true;
        }
    }

    MenuWindow {
        open: root.open
        targetScreen: root.screen
        menuName: "clipboard"
        onCloseRequested: root.open = false
        card.width: 640
        card.height: 92 + Math.max(1, Math.min(8, list.count)) * 48

        Item {
            id: field
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 20
            height: 42

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text === ""
                text: "Clipboard"
                color: Colors.textDim
                font.family: "Noto Serif"
                font.pixelSize: 20
            }

            CapButton {
                id: clearButton
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 150
                radius: Colors.r(8)
                label: root.swedish ? "Rensa historik" : "Clear history"
                enabled: root.entries.length > 0 && !load.running && !wipe.running
                opacity: enabled ? 1 : 0.45
                onClicked: wipe.running = true
            }

            TextInput {
                id: input
                anchors.left: parent.left
                anchors.right: clearButton.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: root.query
                onTextEdited: {
                    root.query = text;
                    list.currentIndex = 0;
                }
                color: Colors.text
                selectionColor: Colors.secondaryContainer
                font.family: "Noto Serif"
                font.pixelSize: 20
                focus: root.open
                clip: true

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape)
                        root.open = false;
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        root.pick(root.shown[list.currentIndex]);
                    else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab)
                        list.incrementCurrentIndex();
                    else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab)
                        list.decrementCurrentIndex();
                    else
                        return;
                    event.accepted = true;
                }
            }
        }

        Text {
            anchors.centerIn: list
            visible: list.count === 0
            text: root.entries.length === 0 ? "History is empty" : "No matches"
            color: Colors.textDim
            font.family: "Noto Serif"
            font.pixelSize: 15
        }

        ListView {
            id: list
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: field.bottom
            anchors.bottom: parent.bottom
            anchors.margins: 20
            anchors.topMargin: 10
            spacing: 6
            clip: true
            model: root.shown
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
                id: entry
                required property var modelData
                readonly property bool current: ListView.isCurrentItem
                width: list.width
                height: 42
                radius: Colors.r(12)
                color: current ? Colors.secondaryContainer : (hover.hovered ? Colors.surfaceContainerHighest : Qt.alpha(Colors.surfaceContainerHigh, 0.7))
                border.color: current ? Colors.primary : Colors.outlineVariant
                border.width: 1
                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }

                HoverHandler {
                    id: hover
                }

                Text {
                    id: kind
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    text: entry.modelData.image ? "\uf03e" : "\uf0c5"
                    color: Colors.primary
                    font.family: Colors.mono
                    font.pixelSize: 15
                }

                Text {
                    anchors.left: kind.right
                    anchors.right: parent.right
                    anchors.leftMargin: 10
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.modelData.text.replace(/\s+/g, " ")
                    elide: Text.ElideRight
                    color: Colors.text
                    font.family: Colors.mono
                    font.pixelSize: 14
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.pick(entry.modelData)
                }
            }
        }
    }
}
