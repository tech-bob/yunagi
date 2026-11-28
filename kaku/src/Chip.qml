import QtQuick
import QtQuick.Controls

// A rounded button in the theme, with an optional tooltip
Button {
    id: chip
    property bool on: false
    property string tip: ""
    property bool filled: false
    flat: true
    focusPolicy: Qt.NoFocus
    font.family: Theme.mono
    font.pixelSize: 12
    padding: 0
    leftPadding: 12
    rightPadding: 12
    implicitHeight: 30
    contentItem: Text {
        text: chip.text
        font: chip.font
        color: chip.highlighted ? Theme.surface : chip.on || chip.hovered ? Theme.text : Theme.outline
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    background: Rectangle {
        radius: Theme.square ? 0 : height / 2
        color: chip.highlighted ? Theme.primary
             : chip.on ? Theme.secondaryContainer
             : chip.hovered ? Theme.surfaceContainerHighest
             : chip.filled ? Theme.surfaceContainer : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
    }
    ToolTip {
        id: tipBox
        visible: chip.hovered && chip.tip !== ""
        delay: 500
        text: chip.tip
        y: -implicitHeight - 8
        padding: 10
        contentItem: Text {
            text: tipBox.text
            color: Theme.text
            font.family: Theme.mono
            font.pixelSize: 12
            lineHeight: 1.3
        }
        background: Rectangle {
            color: Theme.surfaceContainerHighest
            radius: Theme.square ? 0 : 10
            border.width: Theme.square ? 2 : 1
            border.color: Theme.square ? Theme.primary : Theme.outlineVariant
        }
    }
}
