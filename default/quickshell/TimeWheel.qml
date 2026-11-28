import QtQuick

// A number from 0 to highest: the arrows (hold to keep going) or the mouse wheel change it
Column {
    id: tw
    property int value: 0
    property int highest: 59
    property string suffix: ""
    signal picked(int v)
    width: 64
    spacing: 2

    function step(d) {
        const n = highest + 1;
        picked(((value + d) % n + n) % n);
    }

    // Inline components cannot see the file's ids, so the arrow is handed the wheel
    component Arrow: Text {
        id: arrow
        property Item owner
        property int dir: 1
        width: owner ? owner.width : 0
        horizontalAlignment: Text.AlignHCenter
        color: arrowMouse.containsMouse ? Colors.primary : Colors.textDim
        font.family: Colors.mono
        font.pixelSize: 14
        MouseArea {
            id: arrowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: { arrow.owner.step(arrow.dir); hold.interval = 400; hold.start(); }
            onReleased: hold.stop()
            onCanceled: hold.stop()
        }
        Timer {
            id: hold
            repeat: true
            onTriggered: { interval = 70; arrow.owner.step(arrow.dir); }
        }
    }

    Arrow { owner: tw; text: "▲"; dir: 1 }
    Rectangle {
        width: tw.width
        height: 44
        radius: 0
        color: Colors.surfaceContainer
        border.color: numHover.hovered ? Colors.primary : Colors.outlineVariant
        border.width: 1
        // Typed in as well: click, write the number, Enter or Tab
        Row {
            anchors.centerIn: parent
            TextInput {
                id: field
                text: String(tw.value).padStart(2, "0")
                color: Colors.text
                selectionColor: Colors.secondaryContainer
                selectedTextColor: Colors.text
                font.family: Colors.mono
                font.pixelSize: 24
                font.weight: Font.Bold
                maximumLength: String(tw.highest).length
                validator: IntValidator { bottom: 0; top: tw.highest }
                inputMethodHints: Qt.ImhDigitsOnly
                selectByMouse: true
                onActiveFocusChanged: if (activeFocus) selectAll()
                onEditingFinished: {
                    const v = parseInt(text);
                    if (!isNaN(v))
                        tw.picked(Math.min(v, tw.highest));
                    text = Qt.binding(() => String(tw.value).padStart(2, "0"));
                }
            }
            Text {
                text: tw.suffix
                color: Colors.text
                font.family: Colors.mono
                font.pixelSize: 24
                font.weight: Font.Bold
            }
        }
        HoverHandler { id: numHover; cursorShape: Qt.IBeamCursor }
        TapHandler { onTapped: field.forceActiveFocus() }
        WheelHandler {
            onWheel: event => tw.step(event.angleDelta.y > 0 ? 1 : -1)
        }
    }
    Arrow { owner: tw; text: "▼"; dir: -1 }
}
