import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Find (Ctrl+F) and replace (Ctrl+H) at the bottom of the window
Rectangle {
    id: bar
    property TextArea area
    property Document doc
    property bool replacing: false
    property string status: ""
    readonly property string term: visible ? findField.text : ""

    // "3 of 12" beside the field
    function recount() {
        if (!area || findField.text === "") {
            status = "";
            return;
        }
        const c = doc.count(area.textDocument, findField.text, area.selectionStart);
        status = c[0] === 0 ? "No matches" : (c[1] > 0 ? c[1] + " of " + c[0] : c[0] + (c[0] === 1 ? " match" : " matches"));
    }

    // Ctrl+F and Ctrl+H open the bar, and close it again
    function toggle(replace) {
        if (visible && replacing === replace)
            hide();
        else
            show(replace);
    }
    signal done()

    visible: false
    implicitHeight: column.implicitHeight + 16
    color: Theme.surfaceContainerHigh
    radius: Theme.square ? 0 : 14
    border.width: Theme.square ? 2 : 0
    border.color: Theme.primary

    function show(replace) {
        replacing = replace;
        visible = true;
        const sel = area.selectedText;
        if (sel !== "" && sel.indexOf(" ") < 0)
            findField.text = sel;
        findField.forceActiveFocus();
        findField.selectAll();
    }

    function hide() {
        visible = false;
        status = "";
        done();
    }

    function next(backward) {
        if (findField.text === "")
            return;
        const from = backward ? area.selectionStart : area.selectionEnd;
        const m = doc.find(area.textDocument, findField.text, from, backward);
        if (m.length === 0) {
            status = "No matches";
            return;
        }
        area.select(m[0], m[1]);
        recount();
    }

    function replaceOne() {
        if (findField.text === "")
            return;
        const sel = area.selectedText;
        const caseSensitive = findField.text !== findField.text.toLowerCase();
        if (sel !== "" && (caseSensitive ? sel === findField.text : sel.toLowerCase() === findField.text.toLowerCase())) {
            const start = area.selectionStart;
            area.remove(start, area.selectionEnd);
            area.insert(start, replaceField.text);
            area.cursorPosition = start + replaceField.text.length;
        }
        next(false);
    }

    function replaceAll() {
        const n = doc.replaceAll(area.textDocument, findField.text, replaceField.text);
        recount();
        status = n === 1 ? "1 replaced" : n + " replaced";
    }

    component Field: TextField {
        Layout.fillWidth: true
        color: Theme.text
        placeholderTextColor: Theme.outline
        selectionColor: Theme.secondaryContainer
        selectedTextColor: Theme.text
        font.family: Theme.mono
        font.pixelSize: 13
        background: Rectangle {
            color: Theme.surfaceContainerHighest
            radius: Theme.square ? 0 : 8
            border.width: parent.activeFocus ? (Theme.square ? 2 : 1) : 0
            border.color: Theme.primary
        }
        Keys.onEscapePressed: bar.hide()
    }

    component Action: Button {
        flat: true
        font.family: Theme.mono
        font.pixelSize: 12
        focusPolicy: Qt.NoFocus
        contentItem: Text {
            text: parent.text
            font: parent.font
            color: parent.hovered ? Theme.primary : Theme.textDim
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            color: parent.hovered ? Theme.surfaceContainerHighest : "transparent"
            radius: Theme.square ? 0 : 8
        }
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: 8
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 6

        RowLayout {
            spacing: 6
            Field {
                id: findField
                placeholderText: "Find"
                onTextChanged: {
                    // Jump to the first match from where the cursor is while typing
                    if (text !== "" && bar.area) {
                        const m = bar.doc.find(bar.area.textDocument, text, bar.area.selectionStart, false);
                        if (m.length > 0)
                            bar.area.select(m[0], m[1]);
                    }
                    bar.recount();
                }
                Keys.onReturnPressed: event => bar.next(event.modifiers & Qt.ShiftModifier)
                Keys.onEnterPressed: event => bar.next(event.modifiers & Qt.ShiftModifier)
            }
            Text {
                text: bar.status
                color: bar.status === "No matches" ? Theme.primary : Theme.textDim
                font.family: Theme.mono
                font.pixelSize: 12
                Layout.minimumWidth: 90
                horizontalAlignment: Text.AlignHCenter
            }
            Action { text: "Previous"; onClicked: bar.next(true) }
            Action { text: "Next"; onClicked: bar.next(false) }
            Action { text: "Close"; onClicked: bar.hide() }
        }

        RowLayout {
            visible: bar.replacing
            spacing: 6
            Field {
                id: replaceField
                placeholderText: "Replace with"
                Keys.onReturnPressed: bar.replaceOne()
                Keys.onEnterPressed: bar.replaceOne()
            }
            Action { text: "Replace"; onClicked: bar.replaceOne() }
            Action { text: "All"; onClicked: bar.replaceAll() }
        }
    }
}
