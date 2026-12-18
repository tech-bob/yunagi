import QtQuick

// A choice of two side by side in a panel: a name and a line under it
Rectangle {
    id: ch
    property string label
    property string sub
    property bool on: false
    signal picked()
    width: (parent.width - 6) / 2
    height: 54
    radius: 0
    color: on ? Colors.surfaceContainerHighest : (chMouse.containsMouse ? Colors.surfaceContainerHigh : "transparent")
    border.color: on ? Colors.primary : Colors.outlineVariant
    border.width: 1

    Column {
        anchors.centerIn: parent
        spacing: 4

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ch.label
            color: ch.on ? Colors.text : Colors.textDim
            font.family: Colors.mono
            font.pixelSize: 13
            font.weight: Font.Bold
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ch.sub
            color: ch.on ? Colors.primary : Colors.textDim
            font.family: Colors.mono
            font.pixelSize: 11
        }
    }

    MouseArea {
        id: chMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ch.picked()
    }
}
