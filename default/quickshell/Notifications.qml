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
            // A sound for each kind; none with do not disturb or when the app asks for silence
            if (!root.dnd && !(n.hints && n.hints["suppress-sound"]))
                soundGap.play(n.urgency === NotificationUrgency.Critical
                    ? Quickshell.env("HOME") + "/.local/share/yunagi/sounds/critical.oga"
                    : "/usr/share/sounds/freedesktop/stereo/dialog-warning.oga");
        }
    }

    // A burst of notifications sounds once
    Timer {
        id: soundGap
        interval: 600
        // sound: the file to play
        function play(sound) {
            if (running)
                return;
            start();
            Quickshell.execDetached(["pw-play", sound]);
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
                    height: Math.max(nText.implicitHeight, nIcon.implicitSize) + 30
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

                    readonly property var buttons: modelData.actions.filter(x => x.identifier !== "default" && x.text !== "")
                    // Time left as a share, paused while the pointer is on it
                    property real timeLeft: 1

                    RectangularShadow {
                        anchors.fill: parent
                        offset: Qt.vector2d(0, 6)
                        radius: 0
                        blur: 24
                        color: Qt.rgba(0, 0, 0, 0.4)
                    }

                    PanelBackground {
                        border.color: nBox.critical ? "#f7768e" : Colors.frame
                    }

                    HoverHandler { id: nHover }

                    NumberAnimation {
                        target: nBox
                        property: "timeLeft"
                        from: 1
                        to: 0
                        duration: nBox.modelData.expireTimeout > 0 ? nBox.modelData.expireTimeout : 5000
                        running: !nBox.critical
                        paused: running && nHover.hovered
                        onFinished: nBox.modelData.expire()
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            const d = nBox.modelData.actions.find(x => x.identifier === "default") ?? nBox.modelData.actions[0];
                            if (mouse.button === Qt.LeftButton && d)
                                d.invoke();
                            else
                                nBox.modelData.dismiss();
                        }
                    }

                    IconImage {
                        id: nIcon
                        visible: source != ""
                        // Beside the text, in the middle
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.verticalCenter: nText.verticalCenter
                        implicitSize: visible ? 40 : 0
                        source: nBox.modelData.image || (nBox.modelData.appIcon ? Quickshell.iconPath(nBox.modelData.appIcon, true) : "")
                    }

                    Column {
                        id: nText
                        anchors.left: nIcon.visible ? nIcon.right : parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        anchors.topMargin: 14
                        spacing: 4

                        // As a panel's header: where it is from, in small capitals
                        Item {
                            width: parent.width
                            height: 16

                            Text {
                                anchors.left: parent.left
                                anchors.right: nClose.left
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: (nBox.modelData.appName || "Notification").toUpperCase()
                                color: nBox.critical ? "#f7768e" : Colors.primary
                                font.family: Colors.mono
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                font.letterSpacing: 1.5
                            }

                            Text {
                                id: nClose
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰅖"
                                color: closeMouse.containsMouse ? Colors.text : Colors.textDim
                                opacity: nHover.hovered ? 1 : 0
                                font.family: Colors.mono
                                font.pixelSize: 14

                                MouseArea {
                                    id: closeMouse
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: nBox.modelData.dismiss()
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: nBox.modelData.summary || nBox.modelData.appName
                            color: Colors.text
                            font.family: Colors.mono
                            font.pixelSize: 15
                            font.weight: Font.Bold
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
                            font.family: Colors.mono
                            font.pixelSize: 13
                            lineHeight: 1.15
                        }

                        // The app's own buttons, as the panels' buttons
                        Row {
                            visible: nBox.buttons.length > 0
                            topPadding: 6
                            spacing: 6

                            Repeater {
                                model: nBox.buttons
                                Rectangle {
                                    id: nAct
                                    required property var modelData
                                    width: actText.implicitWidth + 24
                                    height: 28
                                    color: actMouse.containsMouse ? Colors.secondaryContainer : "transparent"
                                    border.color: actMouse.containsMouse ? Colors.primary : Colors.outlineVariant
                                    border.width: 1

                                    Text {
                                        id: actText
                                        anchors.centerIn: parent
                                        text: nAct.modelData.text
                                        color: actMouse.containsMouse ? Colors.text : Colors.textDim
                                        font.family: Colors.mono
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        id: actMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: nAct.modelData.invoke()
                                    }
                                }
                            }
                        }
                    }

                    // The time left, as a thin line in the accent that shrinks
                    Rectangle {
                        visible: !nBox.critical
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: Colors.frameWidth
                        width: (parent.width - 2 * Colors.frameWidth) * nBox.timeLeft
                        height: 2
                        color: Colors.primary
                        opacity: 0.8
                    }
                }
            }
        }
    }
}
