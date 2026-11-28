import QtQuick

// A key on the keypad, quiet and nearly one colour: digits and functions outlined,
// operators filled a shade lighter, = light with dark text
Rectangle {
    id: key
    property string label
    // "num", "fn", "op" or "eq"
    property string kind: "num"
    // Lit for a moment when the same key is typed on the keyboard
    property bool flashed: false
    signal activated()

    readonly property bool down: tap.pressed || flashed
    readonly property bool icon: label === "⌫"
    radius: Theme.square ? 0 : 8
    color: kind === "eq" ? (down ? Qt.darker(Theme.text, 1.25) : hover.hovered ? Qt.darker(Theme.text, 1.1) : Theme.text)
         : kind === "op" ? (down ? Theme.outlineVariant : hover.hovered ? Qt.lighter(Theme.surfaceContainerHighest, 1.2) : Theme.surfaceContainerHighest)
         : down ? Theme.surfaceContainerHighest : hover.hovered ? Theme.surfaceContainerHigh : Theme.surfaceContainer
    border.width: kind === "eq" || kind === "op" ? 0 : 1
    border.color: Theme.square ? Theme.outline : Theme.outlineVariant
    scale: down ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: 90 } }

    Text {
        anchors.centerIn: parent
        // The backspace as an outlined icon from the Nerd Font
        text: key.icon ? "\u{f0b5c}" : key.label
        color: key.kind === "eq" ? Theme.page : Theme.text
        font.family: Theme.mono
        font.pixelSize: key.icon ? 26 : 22
        font.weight: Font.Normal
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: key.activated() }
}
