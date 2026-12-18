import QtQuick
import QtQuick.Layouts

GridLayout {
    id: grid
    required property var shortcuts
    columns: width >= 800 ? 2 : 1
    columnSpacing: 28
    rowSpacing: 0

    Repeater {
        model: grid.shortcuts
        Item {
            id: shortcut
            required property var modelData
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: (grid.width - (grid.columns - 1) * grid.columnSpacing) / grid.columns
            implicitHeight: Math.max(38, action.implicitHeight + 14, keys.height + 10)

            Text {
                id: action
                anchors.left: parent.left
                anchors.leftMargin: 4
                anchors.right: keys.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: shortcut.modelData.label
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: Colors.text
                font.family: Colors.mono
                font.pixelSize: 13
            }
            Rectangle {
                id: keys
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(keyText.implicitWidth + 18, parent.width * 0.55)
                height: keyText.implicitHeight + 8
                radius: Colors.r(6)
                color: Colors.surfaceContainerHigh
                Text {
                    id: keyText
                    anchors.centerIn: parent
                    width: parent.width - 18
                    text: shortcut.modelData.value
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: Colors.primary
                    font.family: Colors.mono
                    font.pixelSize: 13
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Qt.alpha(Colors.outlineVariant, 0.4)
            }
        }
    }
}
