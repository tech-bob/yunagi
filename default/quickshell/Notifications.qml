import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects

Scope {
    id: root

    required property bool dnd
    // Main monitor from yunagi-display-scale; empty means the focused one
    property string mainScreen: ""
    ScreenTarget { id: popupTarget }

    NotificationServer {
        id: notifs
        actionsSupported: true
        bodyMarkupSupported: true
        imageSupported: true
        onNotification: n => {
            if (notifs.trackedNotifications.values.length === 0)
                popupTarget.select(Quickshell.screens.find(sc => sc.name === root.mainScreen) ?? null);
            n.tracked = true;
            // A soft sound for ordinary notifications; none with do not disturb, none for
            // critical ones yet, and none for apps that ask for silence
            if (!root.dnd && n.urgency !== NotificationUrgency.Critical && !(n.hints && n.hints["suppress-sound"]))
                soundGap.play();
        }
    }

    // A burst of notifications sounds once
    Timer {
        id: soundGap
        interval: 600
        function play() {
            if (running)
                return;
            start();
            Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/dialog-information.oga"]);
        }
    }

    PanelWindow {
        visible: popupTarget.screen !== null && !root.dnd && notifs.trackedNotifications.values.length > 0
        screen: popupTarget.screen
        implicitWidth: 410 + 40
        implicitHeight: notifCol.implicitHeight + 40
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        // Top right, lined up with the bar's panels (10 px from the edge)
        anchors {
            top: true
            right: true
        }
        margins {
            top: Colors.panelTop - 14
        }

        Column {
            id: notifCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 20
            anchors.rightMargin: 10
            spacing: 8

            Repeater {
                model: notifs.trackedNotifications

                Item {
                    id: nBox
                    required property var modelData
                    readonly property bool critical: modelData.urgency === NotificationUrgency.Critical
                    width: notifCol.width
                    height: Math.max(nText.implicitHeight, nIcon.implicitSize) + 36
                    opacity: 0
                    transform: Translate {
                        id: nSlide
                        y: -20
                    }
                    Component.onCompleted: nIn.start()

                    ParallelAnimation {
                        id: nIn
                        NumberAnimation {
                            target: nBox
                            property: "opacity"
                            to: 1
                            duration: 220
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
                        }
                        NumberAnimation {
                            target: nSlide
                            property: "y"
                            to: 0
                            duration: 300
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
                        }
                    }

                    RectangularShadow {
                        anchors.fill: parent
                        offset: Qt.vector2d(0, 6)
                        radius: 0
                        blur: 24
                        color: Qt.rgba(0, 0, 0, 0.4)
                    }

                    PanelBackground {
                        border.color: nBox.critical ? "#f7768e" : Colors.outlineVariant
                    }

                    Timer {
                        running: !nBox.critical
                        interval: nBox.modelData.expireTimeout > 0 ? nBox.modelData.expireTimeout : 4000
                        onTriggered: nBox.modelData.expire()
                    }

                    IconImage {
                        id: nIcon
                        visible: source != ""
                        // In the middle of the notification, beside the text
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: visible ? 40 : 0
                        source: nBox.modelData.image || (nBox.modelData.appIcon ? Quickshell.iconPath(nBox.modelData.appIcon, true) : "")
                    }

                    Column {
                        id: nText
                        anchors.left: nIcon.visible ? nIcon.right : parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 16
                        anchors.rightMargin: 18
                        spacing: 4

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: nBox.modelData.summary || nBox.modelData.appName
                            color: Colors.text
                            font.family: "Noto Serif"
                            font.pixelSize: 19
                        }

                        Text {
                            visible: text !== ""
                            width: parent.width
                            wrapMode: Text.Wrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                            textFormat: Text.StyledText
                            text: nBox.modelData.body
                            color: Colors.textDim
                            font.pixelSize: 16
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            const a = nBox.modelData.actions;
                            if (mouse.button === Qt.LeftButton && a.length > 0)
                                a[0].invoke();
                            else
                                nBox.modelData.dismiss();
                        }
                    }
                }
            }
        }
    }
}
