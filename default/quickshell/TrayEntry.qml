import QtQuick

// A row in the tray menu
Rectangle {
    id: en
    property string label: ""
    property bool check: false
    property bool checked: false
    property bool more: false
    // The column, to size the menu after the longest entry (ids in TrayMenu are out of reach here)
    property var owner: null
    signal picked()

    width: parent ? parent.width : 0
    height: 28
    radius: Colors.r(6)
    opacity: enabled ? 1 : 0.4
    color: mouse.containsMouse && enabled ? Qt.alpha(Colors.primary, 0.18) : "transparent"
    Component.onCompleted: if (owner) owner.widest = Math.max(owner.widest, name.implicitWidth + (check ? 26 : 0) + (more ? 22 : 0) + 36)
    onLabelChanged: if (owner) owner.widest = Math.max(owner.widest, name.implicitWidth + (check ? 26 : 0) + (more ? 22 : 0) + 36)

    Text {
        id: mark
        visible: en.check
        anchors.verticalCenter: parent.verticalCenter
        x: 10
        text: en.checked ? "󰄬" : ""
        color: Colors.primary
        font.family: Colors.mono
        font.pixelSize: 13
    }

    Text {
        id: name
        anchors.verticalCenter: parent.verticalCenter
        x: en.check ? 34 : 10
        width: parent.width - x - (en.more ? 28 : 10)
        elide: Text.ElideRight
        text: en.label
        color: mouse.containsMouse && en.enabled ? Colors.text : Colors.textDim
        font.family: "Noto Sans"
        font.pixelSize: 13
    }

    Text {
        visible: en.more
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: 8
        text: "󰅂"
        color: Colors.textDim
        font.family: Colors.mono
        font.pixelSize: 12
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: en.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (en.enabled) en.picked()
    }
}
