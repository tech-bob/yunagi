import QtQuick
import Utsu

// The card in the corner after a screenshot, in the look of Yunagi's panels. Hover for Edit,
// Copy, the folder, pin and close; drag it into another app. It fades after 7 seconds
// unless the pointer is on it or it is pinned.
Window {
    id: win
    visible: false
    color: "transparent"
    title: "Utsu"

    // The image's shape within limits, with a line under it
    readonly property real ratio: Math.max(0.2, shot.implicitWidth / Math.max(1, shot.implicitHeight))
    readonly property real imageH: Math.max(90, Math.min(190, 256 / ratio))
    readonly property real cardW: Math.max(240, Math.min(280, imageH * ratio + 16))
    readonly property real cardH: imageH + 16 + 44
    width: cardW
    height: cardH

    property bool pinned: false
    property bool copied: Snap.copied
    property bool justCopied: false
    property bool leaving: false

    function close() {
        leaving = true;
        bye.start();
    }

    Timer {
        running: !win.pinned && !hover.hovered && !win.leaving && !drag.active
        interval: 7000
        onTriggered: win.close()
    }

    Timer {
        id: copiedTimer
        interval: 1500
        onTriggered: win.justCopied = false
    }

    Item {
        id: card
        width: win.cardW
        height: win.cardH

        // Slides in from the right
        x: win.leaving ? win.cardW + 20 : 0
        opacity: win.leaving ? 0 : 1
        Component.onCompleted: { x = win.cardW + 20; x = Qt.binding(() => win.leaving ? win.cardW + 20 : 0); }
        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 220 } }

        SequentialAnimation {
            id: bye
            PauseAnimation { duration: 240 }
            ScriptAction { script: Qt.quit() }
        }

        Panel {
            border.color: win.pinned ? Theme.primary : Theme.square ? Theme.primary : Theme.outlineVariant
        }

        HoverHandler { id: hover }

        // Dragging the card hands the file to another app, and keeps the card
        DragHandler {
            id: drag
            target: null
            onActiveChanged: if (active) { win.pinned = true; Snap.pin(true); }
        }

        Item {
            Drag.active: drag.active
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.mimeData: { "text/uri-list": Snap.shot.toString() + "\r\n" }
            Drag.imageSource: Snap.shot
        }

        Item {
            id: frame
            x: 8
            y: 8
            width: parent.width - 16
            height: win.imageH
            clip: true

            Rectangle {
                anchors.fill: parent
                color: Theme.surface
            }

            Image {
                id: shot
                anchors.fill: parent
                source: Snap.shot
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }

            // The controls, over a darker image
            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(Theme.surface, 0.62)
                opacity: hover.hovered ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 120 } }

                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Button { label: "Edit"; onClicked: { Snap.edit(Snap.path); win.close(); } }
                    Button {
                        label: win.justCopied ? "Copied" : "Copy"
                        strong: true
                        onClicked: {
                            Snap.copyImage(Snap.path);
                            win.copied = true;
                            win.justCopied = true;
                            copiedTimer.restart();
                        }
                    }
                }
            }
        }

        // Under the image, as a panel's header: what it is and what became of it
        Item {
            x: 8
            y: frame.y + frame.height
            width: parent.width - 16
            height: 44

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    text: "Screenshot"
                    color: Theme.text
                    font.family: Theme.mono
                    font.pixelSize: 13
                    font.weight: Font.Bold
                }

                Text {
                    text: [win.copied ? "COPIED" : "", Snap.saved ? "SAVED" : ""].filter(t => t).join(" · ")
                        + (shot.sourceSize.width > 0 ? "  " + shot.sourceSize.width + "×" + shot.sourceSize.height : "")
                    color: Theme.primary
                    font.family: Theme.mono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    font.letterSpacing: 1.2
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                opacity: hover.hovered || win.pinned ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
                Icon { glyph: 0xf0dcf; onClicked: Snap.showInFolder(Snap.path) }
                Icon {
                    glyph: win.pinned ? 0xf0403 : 0xf0931
                    on: win.pinned
                    onClicked: { win.pinned = !win.pinned; Snap.pin(win.pinned); }
                }
                Icon { glyph: 0xf0156; onClicked: win.close() }
            }
        }
    }

    component Icon: Rectangle {
        id: ic
        property int glyph: 0
        property bool on: false
        signal clicked()
        width: 28
        height: 28
        radius: 0
        color: ic.on ? Theme.secondaryContainer : icMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"
        border.color: ic.on || icMouse.containsMouse ? Theme.primary : "transparent"
        border.width: 1

        Text {
            anchors.centerIn: parent
            text: String.fromCodePoint(ic.glyph)
            color: ic.on ? Theme.primary : icMouse.containsMouse ? Theme.text : Theme.textDim
            font.family: Theme.mono
            font.pixelSize: 15
        }

        MouseArea {
            id: icMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ic.clicked()
        }
    }

    // As the panels' buttons: framed, bold monospace; the strong one filled
    component Button: Rectangle {
        id: btn
        property string label: ""
        property bool strong: false
        signal clicked()
        width: Math.max(76, btnText.implicitWidth + 28)
        height: 32
        radius: 0
        color: strong ? (btnMouse.containsMouse ? Theme.primary : Theme.secondaryContainer)
             : btnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainer
        border.color: strong || btnMouse.containsMouse ? Theme.primary : Theme.outlineVariant
        border.width: 1

        Text {
            id: btnText
            anchors.centerIn: parent
            text: btn.label
            color: btn.strong && btnMouse.containsMouse ? Theme.surface : Theme.text
            font.family: Theme.mono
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
}
