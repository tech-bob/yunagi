import QtQuick
import Utsu

// A square icon button in the toolbar, as the panels' buttons, with its name and key below
Rectangle {
    id: tb
    property int glyph: 0
    property string tip: ""
    property bool on: false
    // The main action: filled and framed in the accent, like a panel's strong button
    property bool strong: false
    property bool dim: false
    signal clicked()

    width: 34
    height: 34
    radius: 0
    color: strong ? (mouse.containsMouse ? Theme.primary : Theme.secondaryContainer)
         : on ? Theme.secondaryContainer
         : mouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"
    border.color: strong || on || mouse.containsMouse ? Theme.primary : "transparent"
    border.width: 1

    Text {
        anchors.centerIn: parent
        text: String.fromCodePoint(tb.glyph)
        color: tb.strong && mouse.containsMouse ? Theme.surface
             : tb.on || tb.strong ? Theme.primary
             : mouse.containsMouse ? Theme.text : Theme.textDim
        opacity: tb.dim ? 0.4 : 1
        font.family: Theme.mono
        font.pixelSize: 17
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tb.clicked()
    }

    Item {
        visible: mouse.containsMouse && tb.tip !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height + 10
        width: tipText.implicitWidth + 18
        height: 26
        z: 10

        Panel {}

        Text {
            id: tipText
            anchors.centerIn: parent
            text: tb.tip
            color: Theme.text
            font.family: Theme.mono
            font.pixelSize: 12
        }
    }
}
