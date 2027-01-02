import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

// An app started from the launcher that has no window yet: its icon bounces at the bottom of
// the screen. Quick apps never show it.
Scope {
    id: root

    readonly property var app: Apps.starting
    property bool shown: false
    property int before: 0

    onAppChanged: {
        shown = false;
        before = ToplevelManager.toplevels.values.length;
        if (app) {
            delay.restart();
            limit.restart();
        }
    }

    // A new window, or the app's own window coming to the front, ends it
    readonly property int count: ToplevelManager.toplevels.values.length
    onCountChanged: {
        if (count > before)
            Apps.starting = null;
        else
            before = count;
    }
    readonly property var front: ToplevelManager.activeToplevel
    onFrontChanged: if (app && front && DesktopEntries.heuristicLookup(front.appId)?.id === app.id) Apps.starting = null

    Timer {
        id: delay
        interval: 400
        onTriggered: root.shown = root.app !== null
    }

    // Some apps never open a window
    Timer {
        id: limit
        interval: 10000
        onTriggered: Apps.starting = null
    }

    LazyLoader {
        active: root.shown

        PanelWindow {
            screen: Apps.startingScreen
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "starting"
            anchors.bottom: true
            margins.bottom: 90
            implicitWidth: card.width
            implicitHeight: card.height
            mask: Region {}

            Rectangle {
                id: card
                width: row.width + 36
                height: 64
                radius: Colors.r(16)
                color: Qt.alpha(Colors.surfaceContainer, Colors.menuAlpha)
                border.color: Colors.frame
                border.width: Colors.frameWidth

                Row {
                    id: row
                    anchors.centerIn: parent
                    spacing: 14

                    IconImage {
                        id: icon
                        property real lift: 0
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: 4 - lift
                        implicitSize: 36
                        source: Quickshell.iconPath(root.app?.icon ?? "", "application-x-executable")

                        SequentialAnimation on lift {
                            loops: Animation.Infinite
                            NumberAnimation { to: 8; duration: 280; easing.type: Easing.OutQuad }
                            NumberAnimation { to: 0; duration: 280; easing.type: Easing.InQuad }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Starting " + (root.app?.name ?? "") + "…"
                        color: Colors.text
                        font.family: Colors.mono
                        font.pixelSize: 14
                    }
                }
            }
        }
    }
}
