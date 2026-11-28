import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 360
    height: 540
    minimumWidth: 280
    minimumHeight: 420
    visible: true
    color: Theme.page
    title: "Kazu"

    Calc { id: calc }

    // The key typed on the keyboard lights up on the keypad
    property string flashed: ""
    Timer { id: flashTimer; interval: 120; onTriggered: win.flashed = "" }
    function flash(label) {
        flashed = label;
        flashTimer.restart();
    }

    function press(label) {
        if (/^[0-9]$/.test(label)) calc.digit(label);
        else if (label === ".") calc.point();
        else if (["+", "−", "×", "÷", "^"].includes(label)) calc.op(label);
        else if (label === "=") calc.equals();
        else if (label === "AC") calc.clear();
        else if (label === "⌫") calc.backspace();
        else if (label === "±") calc.sign();
        else if (label === "%") calc.percent();
    }

    // The numpad with NumLock off sends navigation keys; they are digits here all the same
    readonly property var numpad: ({
        [Qt.Key_Insert]: "0", [Qt.Key_End]: "1", [Qt.Key_Down]: "2", [Qt.Key_PageDown]: "3",
        [Qt.Key_Left]: "4", [Qt.Key_Clear]: "5", [Qt.Key_Right]: "6", [Qt.Key_Home]: "7",
        [Qt.Key_Up]: "8", [Qt.Key_PageUp]: "9", [Qt.Key_Delete]: "."
    })

    readonly property var byKey: ({
        [Qt.Key_Plus]: "+", [Qt.Key_Minus]: "−", [Qt.Key_Asterisk]: "×", [Qt.Key_Slash]: "÷",
        [Qt.Key_AsciiCircum]: "^", [Qt.Key_Dead_Circumflex]: "^", [Qt.Key_Percent]: "%",
        [Qt.Key_Equal]: "=", [Qt.Key_Period]: ".", [Qt.Key_Comma]: "."
    })

    Item {
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            const ctrl = event.modifiers & (Qt.ControlModifier | Qt.MetaModifier);
            if (ctrl && event.key === Qt.Key_C) { calc.copy(); event.accepted = true; return; }
            if (ctrl && event.key === Qt.Key_V) { calc.paste(); event.accepted = true; return; }
            if (ctrl)
                return;
            let label = "";
            if ((event.modifiers & Qt.KeypadModifier) && win.numpad[event.key] !== undefined)
                label = win.numpad[event.key];
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) label = "=";
            else if (event.key === Qt.Key_Backspace) label = "⌫";
            else if (event.key === Qt.Key_Escape) label = "AC";
            // By key as well as by character: dead keys (^ on a Swedish keyboard) and some
            // layouts send no character
            else if (win.byKey[event.key] !== undefined) label = win.byKey[event.key];
            else {
                const t = event.text;
                const map = { "+": "+", "-": "−", "*": "×", "x": "×", "X": "×", "/": "÷", "^": "^",
                              "%": "%", "=": "=", ".": ".", ",": ".", "c": "AC", "C": "AC", "s": "±", "S": "±" };
                if (/^[0-9]$/.test(t)) label = t;
                else if (map[t] !== undefined) label = map[t];
            }
            if (label === "")
                return;
            win.press(label);
            win.flash(label);
            event.accepted = true;
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 16

            // The sum so far, and the number
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 110

                Text {
                    id: exprText
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: displayText.top
                    anchors.rightMargin: 6
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideLeft
                    text: calc.expression
                    color: Theme.textDim
                    font.family: Theme.mono
                    font.pixelSize: 16
                }

                Text {
                    id: displayText
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 6
                    height: 76
                    horizontalAlignment: Text.AlignRight
                    verticalAlignment: Text.AlignBottom
                    // Long numbers shrink to fit rather than run off
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 18
                    text: calc.display
                    color: calc.failed ? Theme.primary : Theme.text
                    font.family: Theme.mono
                    font.pixelSize: calc.failed ? 26 : 64
                    font.weight: Font.Light
                }
            }

            // A thin line between the number and the keys
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.outlineVariant
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: win.height * 0.62
                columns: 4
                rowSpacing: 12
                columnSpacing: 12

                Repeater {
                    model: [
                        ["AC", "fn"], ["±", "fn"], ["%", "fn"], ["÷", "op"],
                        ["7", "num"], ["8", "num"], ["9", "num"], ["×", "op"],
                        ["4", "num"], ["5", "num"], ["6", "num"], ["−", "op"],
                        ["1", "num"], ["2", "num"], ["3", "num"], ["+", "op"],
                        ["0", "num"], [".", "num"], ["⌫", "fn"], ["=", "eq"]
                    ]
                    Key {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        label: modelData[0]
                        kind: modelData[1]
                        flashed: win.flashed === modelData[0]
                        onActivated: win.press(modelData[0])
                    }
                }
            }
        }
    }
}
