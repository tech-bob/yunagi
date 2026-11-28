import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects

Scope {
    id: root

    property bool open: false
    ScreenTarget { id: popupTarget }
    readonly property var screen: popupTarget.screen
    property string query: ""
    // Menu size, set in the settings menu (Settings → Menu size)
    readonly property real size: Number(sizeFile.text().trim()) || 1

    FileView {
        id: sizeFile
        path: Quickshell.env("HOME") + "/.local/state/yunagi/menu-size"
        // Missing until a size is chosen in Settings
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    readonly property var apps: {
        const q = query.trim().toLowerCase();
        const all = DesktopEntries.applications.values.filter(a => !a.noDisplay);
        if (q === "")
            return all.slice().sort((a, b) => a.name.localeCompare(b.name));
        const score = a => {
            const n = a.name.toLowerCase();
            if (n.startsWith(q))
                return 0;
            if (n.includes(q))
                return 1;
            const extra = [a.genericName, a.comment].concat(a.keywords).join(" ").toLowerCase();
            return extra.includes(q) ? 2 : -1;
        };
        return all.map(a => ({ a: a, s: score(a) }))
            .filter(x => x.s >= 0)
            .sort((x, y) => x.s - y.s || x.a.name.localeCompare(y.a.name))
            .map(x => x.a);
    }

    function toggle() {
        if (open) {
            open = false;
            return;
        }
        if (!popupTarget.select())
            return;
        query = "";
        open = true;
    }

    function launch(app) {
        if (!app)
            return;
        open = false;
        if (app.runInTerminal)
            Quickshell.execDetached(["kitty", "-e"].concat(app.command));
        else
            app.execute();
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void {
            root.toggle();
        }
    }

    PanelWindow {
        visible: root.screen !== null && (root.open || box.opacity > 0)
        screen: root.screen
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.namespace: "launcher"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: root.open = false
        }

        RectangularShadow {
            anchors.fill: box
            opacity: box.opacity
            scale: box.scale
            offset: Qt.vector2d(0, 12)
            radius: box.radius
            blur: 48
            color: Qt.rgba(0, 0, 0, 0.45)
        }

        Rectangle {
            id: box
            opacity: root.open ? 1 : 0
            scale: (root.open ? 1 : 0.96) * root.size
            Behavior on opacity {
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: 300
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
                }
            }
            Behavior on height {
                NumberAnimation {
                    duration: 300
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
                }
            }
            readonly property int cols: 5
            readonly property int tile: 112
            width: cols * (tile + 10) - 10 + 40
            height: 136 + Math.max(1, Math.min(3, Math.ceil(grid.count / cols))) * (tile + 10)
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            radius: Colors.r(16)
            border.color: Colors.frame
            border.width: Colors.frameWidth
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(Colors.surface, Colors.panelAlpha) }
                GradientStop { position: 0.75; color: Qt.alpha(Colors.surfaceContainer, Colors.panelAlpha) }
                GradientStop { position: 1; color: Qt.alpha(Colors.surfaceContainerHigh, Colors.panelAlpha) }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Rectangle {
                id: field
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 20
                height: 40
                radius: Colors.r(10)
                color: Colors.surfaceContainer

                Text {
                    id: glyph
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\uf002"
                    color: Colors.primary
                    font.family: Colors.mono
                    font.pixelSize: 14
                }

                Text {
                    anchors.left: input.left
                    anchors.verticalCenter: parent.verticalCenter
                    visible: input.text === ""
                    text: "Search apps…"
                    color: Colors.textDim
                    font.family: Colors.mono
                    font.pixelSize: 14
                }

                TextInput {
                    id: input
                    anchors.left: glyph.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.query
                    onTextEdited: {
                        root.query = text;
                        grid.currentIndex = 0;
                    }
                    color: Colors.text
                    selectionColor: Colors.secondaryContainer
                    font.family: Colors.mono
                    font.pixelSize: 14
                    focus: root.open
                    clip: true

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Escape)
                            root.open = false;
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                            root.launch(root.apps[grid.currentIndex]);
                        else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab)
                            grid.moveCurrentIndexRight();
                        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab)
                            grid.moveCurrentIndexLeft();
                        else if (event.key === Qt.Key_Down)
                            grid.moveCurrentIndexDown();
                        else if (event.key === Qt.Key_Up)
                            grid.moveCurrentIndexUp();
                        else
                            return;
                        event.accepted = true;
                    }
                }
            }

            GridView {
                id: grid
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: field.bottom
                anchors.bottom: footer.top
                anchors.margins: 20
                anchors.bottomMargin: 4
                anchors.topMargin: 14
                anchors.rightMargin: 10
                cellWidth: box.tile + 10
                cellHeight: box.tile + 10
                clip: true
                model: root.apps
                highlightMoveDuration: 0
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool current: GridView.isCurrentItem
                    width: box.tile
                    height: box.tile
                    radius: Colors.r(12)
                    color: current ? Colors.surfaceContainerHighest : (hover.hovered ? Colors.surfaceContainerHigh : Qt.alpha(Colors.surfaceContainerHigh, 0))
                    border.color: current ? Colors.primary : "transparent"
                    border.width: 1
                    Behavior on color {
                        ColorAnimation {
                            duration: 150
                        }
                    }

                    HoverHandler {
                        id: hover
                    }

                    IconImage {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 16
                        implicitSize: 48
                        source: Quickshell.iconPath(modelData.icon, "application-x-executable")
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 8
                        anchors.bottomMargin: 10
                        height: 32
                        text: modelData.name
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        lineHeight: 0.9
                        color: parent.current ? Colors.primary : Colors.text
                        font.family: Colors.mono
                        font.pixelSize: 12
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.launch(modelData)
                    }
                }
            }

            Item {
                id: footer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 20
                anchors.bottomMargin: 14
                height: 30

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: grid.count + (grid.count === 1 ? " app" : " apps") + "   ·   ← → ↑ ↓ choose   ·   Enter start"
                    color: Colors.textDim
                    font.family: Colors.mono
                    font.pixelSize: 12
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\uf011"
                    color: powerHover.hovered ? Colors.primary : Colors.textDim
                    font.family: Colors.mono
                    font.pixelSize: 18
                    HoverHandler { id: powerHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            root.open = false;
                            Quickshell.execDetached(["qs", "ipc", "call", "power", "toggle"]);
                        }
                    }
                }
            }
        }
    }
}
