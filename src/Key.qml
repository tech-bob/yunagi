import QtQuick

// A key on the keypad: digits plain, functions quieter, operators tinted, = in the accent
Rectangle {
    id: key
    property string label
    // "num", "fn", "op" or "eq"
    property string kind: "num"
    // Lit for a moment when the same key is typed on the keyboard
    property bool flashed: false
    signal activated()

    readonly property bool down: tap.pressed || flashed
    radius: Theme.square ? 0 : 14
    color: kind === "eq" ? (down ? Qt.darker(Theme.primary, 1.2) : hover.hovered ? Qt.lighter(Theme.primary, 1.1) : Theme.primary)
         : kind === "op" ? (down ? Theme.secondaryContainer : hover.hovered ? Qt.lighter(Theme.surfaceContainerHighest, 1.15) : Theme.surfaceContainerHighest)
         : down ? Theme.surfaceContainerHighest : hover.hovered ? Theme.surfaceContainerHigh : Theme.surfaceContainer
    border.width: Theme.square ? 1 : 0
    border.color: kind === "eq" ? Theme.primary : Theme.outlineVariant
    scale: down ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: 90 } }

    Text {
        anchors.centerIn: parent
        text: key.label
        color: key.kind === "eq" ? Theme.surface : key.kind === "op" ? Theme.primary : key.kind === "fn" ? Theme.textDim : Theme.text
        font.family: Theme.mono
        font.pixelSize: key.kind === "num" ? 24 : 22
        font.weight: key.kind === "num" ? Font.Normal : Font.DemiBold
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: key.activated() }
}
