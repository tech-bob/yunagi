import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

// Apps at the bottom of the screen: the pinned ones, then others that are open. Out on an
// empty workspace; with a window there it hides until the pointer touches the bottom edge.
Scope {
    id: root

    // Open windows by desktop id
    readonly property var windows: {
        // The lookup does not notice when the app list is read, so ask for the list too
        DesktopEntries.applications.values;
        const out = {};
        for (const w of ToplevelManager.toplevels.values) {
            const app = DesktopEntries.heuristicLookup(w.appId);
            if (app)
                (out[app.id] = out[app.id] || []).push(w);
        }
        return out;
    }
    readonly property var ids: {
        // An app that has been uninstalled stays pinned but is not shown
        const installed = DesktopEntries.applications.values.map(a => a.id);
        const pinned = Apps.pinned.filter(id => installed.includes(id));
        return pinned.concat(Object.keys(windows).filter(id => !pinned.includes(id)).sort());
    }

    // The app's window, the next one if it is already in front, or a new one
    function activate(id) {
        const open = windows[id] || [];
        if (open.length === 0)
            Apps.launch(DesktopEntries.byId(id));
        else
            open[(open.findIndex(w => w.activated) + 1) % open.length].activate();
    }

    Variants {
        model: Apps.dock ? Quickshell.screens : []

        PanelWindow {
            id: win
            required property var modelData
            readonly property var workspace: Hyprland.monitorFor(modelData)?.activeWorkspace ?? null
            readonly property bool empty: !workspace || workspace.toplevels.values.length === 0
            // The app whose menu is open
            property string menuId: ""
            property bool lingering: false
            readonly property bool out: empty || hover.hovered || lingering

            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "dock"
            anchors { bottom: true; left: true; right: true }
            implicitHeight: 128
            mask: Region { item: reach }

            // Stay a moment after the pointer leaves
            Timer {
                id: linger
                interval: 400
                onTriggered: {
                    win.lingering = false;
                    win.menuId = "";
                }
            }

            // Where the pointer counts: the dock and the gap below it, with the label row while a
            // menu is open; only the screen edge while the dock is hidden. The dock is inside it, as
            // a hovered icon would take the pointer from an item beside it
            Item {
                id: reach
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: card.width
                height: !win.out ? 2 : win.menuId !== "" ? parent.height : card.height + 10

                HoverHandler {
                    id: hover
                    onHoveredChanged: {
                        if (hovered) {
                            linger.stop();
                            win.lingering = true;
                        } else {
                            linger.restart();
                        }
                    }
                }

                Rectangle {
                    id: card
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: win.out ? 10 : -height - 4
                    width: row.width + 20
                    height: 68
                    radius: Colors.r(16)
                    // Only the icons on the wallpaper; a shelf behind them over a window
                    color: Qt.alpha(Colors.surface, win.empty ? 0 : Colors.barAlpha)
                    border.color: win.empty ? Qt.alpha(Colors.frame, 0) : Colors.frame
                    border.width: Colors.frameWidth
                    Behavior on color { ColorAnimation { duration: 240 } }
                    Behavior on anchors.bottomMargin {
                        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                    }

                    Row {
                        id: row
                        anchors.centerIn: parent
                        spacing: 4

                        DockItem {
                            label: "Apps"
                            onActivated: Quickshell.execDetached(["qs", "ipc", "call", "launcher", "toggle"])
                            Text {
                                anchors.centerIn: parent
                                text: "\uf00a"
                                color: Colors.primary
                                font.family: Colors.mono
                                font.pixelSize: 28
                            }
                        }

                        Repeater {
                            model: ScriptModel { values: root.ids }

                            DockItem {
                                id: item
                                required property string modelData
                                readonly property var app: DesktopEntries.byId(modelData)
                                readonly property var open: root.windows[modelData] || []
                                menuOpen: win.menuId === modelData
                                label: menuOpen ? (Apps.pinned.includes(modelData) ? "Remove from dock" : "Keep in dock") : app?.name ?? ""
                                onActivated: {
                                    starting = open.length === 0;
                                    root.activate(modelData);
                                }
                                onOpenChanged: if (open.length > 0) starting = false

                                // Started but no window yet: the icon bounces, for 10 s at most
                                property bool starting: false
                                property real lift: 0
                                Timer {
                                    running: item.starting
                                    interval: 10000
                                    onTriggered: item.starting = false
                                }
                                SequentialAnimation {
                                    running: item.starting
                                    loops: Animation.Infinite
                                    alwaysRunToEnd: true
                                    NumberAnimation { target: item; property: "lift"; to: 10; duration: 280; easing.type: Easing.OutQuad }
                                    NumberAnimation { target: item; property: "lift"; to: 0; duration: 280; easing.type: Easing.InQuad }
                                }
                                onMenuRequested: win.menuId = menuOpen ? "" : modelData
                                onLabelPressed: {
                                    win.menuId = "";
                                    Apps.togglePin(modelData);
                                }

                                IconImage {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: -item.lift
                                    implicitSize: 40
                                    source: Quickshell.iconPath(item.app?.icon ?? "", "application-x-executable")
                                }

                                // The workspaces its windows are on
                                readonly property string places: Hyprland.toplevels.values
                                    .filter(t => item.open.includes(t.wayland) && t.workspace?.id > 0)
                                    .map(t => t.workspace.id).filter((id, i, all) => all.indexOf(id) === i)
                                    .sort((a, b) => a - b).join(" ")
                                Rectangle {
                                    visible: item.places !== ""
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    width: Math.max(height, place.width + 8)
                                    height: 16
                                    radius: Colors.r(8)
                                    color: Colors.surfaceContainerHighest
                                    border.color: Colors.frame
                                    border.width: 1

                                    Text {
                                        id: place
                                        anchors.centerIn: parent
                                        text: item.places
                                        color: Colors.text
                                        font.family: Colors.mono
                                        font.pixelSize: 10
                                    }
                                }

                                // Open: a dot, longer for the app in front
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    visible: item.open.length > 0
                                    width: item.open.some(w => w.activated) ? 14 : 4
                                    height: 4
                                    radius: Colors.r(2)
                                    color: Colors.primary
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    component DockItem: Rectangle {
        id: box
        property string label
        property bool menuOpen: false
        signal activated()
        signal menuRequested()
        signal labelPressed()

        width: 52
        height: 52
        radius: Colors.r(12)
        scale: area.pressed ? 0.88 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        color: mouse.hovered || menuOpen ? Colors.surfaceContainerHighest : Qt.alpha(Colors.surfaceContainerHighest, 0)
        Behavior on color { ColorAnimation { duration: 150 } }

        HoverHandler { id: mouse }

        MouseArea {
            id: area
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => event.button === Qt.RightButton ? box.menuRequested() : box.activated()
        }

        // The name while pointed at; after a right click the button that pins or unpins
        Rectangle {
            visible: mouse.hovered || box.menuOpen
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: 14
            width: name.width + 20
            height: 28
            radius: Colors.r(8)
            color: box.menuOpen && press.hovered ? Colors.surfaceContainerHighest : Colors.surfaceContainer
            border.color: box.menuOpen ? Colors.primary : Colors.frame
            border.width: Colors.frameWidth

            Text {
                id: name
                anchors.centerIn: parent
                text: box.label
                color: Colors.text
                font.family: Colors.mono
                font.pixelSize: 12
            }

            HoverHandler { id: press }

            MouseArea {
                anchors.fill: parent
                enabled: box.menuOpen
                onClicked: box.labelPressed()
            }
        }
    }
}
