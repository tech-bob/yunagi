import QtQuick

Item {
    id: ph
    property string icon: ""
    property color iconColor: Colors.text
    // A picture instead of the glyph (e.g. the robot)
    property string iconSource: ""
    property string title: ""
    property string mood: ""
    property bool on: false
    property bool hasSwitch: true
    // Icon and title in the middle instead of on the left
    property bool centered: false
    signal toggled()
    width: parent.width
    height: 40

    Row {
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: ph.centered ? parent.horizontalCenter : undefined
        spacing: 14

        Image {
            visible: ph.iconSource !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 24
            sourceSize: Qt.size(48, 48)
            source: ph.iconSource
        }

        Text {
            visible: ph.iconSource === ""
            anchors.verticalCenter: parent.verticalCenter
            text: ph.icon
            color: ph.iconColor
            font.family: Colors.mono
            font.pixelSize: 24
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                text: ph.title
                color: Colors.text
                font.family: Colors.mono
                font.pixelSize: 17
                font.weight: Font.Bold
            }

            Text {
                text: ph.mood
                color: Colors.primary
                font.family: Colors.mono
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 1.5
            }
        }
    }

    ToggleSwitch {
        visible: ph.hasSwitch
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        on: ph.on
        onToggled: ph.toggled()
    }
}
