import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// One tab: a file in a card, line numbers on the left when they are on
Item {
    id: editor
    property alias area: area
    property alias doc: doc
    readonly property bool modified: area.textDocument.modified
    readonly property bool blank: doc.path === "" && area.length === 0 && !modified
    // Code mode: monospace, line numbers, no wrapping; set from the file type when a file opens
    property bool code: false
    readonly property bool mono: code
    readonly property bool wrap: !code
    // Line numbers, chosen per mode in the settings
    property bool textLines: false
    property bool codeLines: true
    // Text mode: a readable column in the middle, or the full width
    property bool centered: true
    readonly property bool numbers: code ? codeLines : textLines
    // Font for text mode
    property string family: "Noto Sans"
    property int size: 12  // pt
    // The search while the find bar is open; every match is marked
    property string term: ""
    readonly property int line: doc.line(area.textDocument, area.cursorPosition)
    readonly property int column: doc.column(area.textDocument, area.cursorPosition)
    readonly property int words: {
        const t = area.text.trim();
        return t === "" ? 0 : t.split(/\s+/).length;
    }

    Document { id: doc }

    // Markdown is styled in .md files and new pages; plain .txt and code are left as they are
    readonly property bool markdown: !code && (doc.path === "" || /\.(md|markdown)$/i.test(doc.path))
    // Reading mode: the Markdown rendered, without its marks
    property bool reading: false
    readonly property bool showReader: reading && markdown

    function render() {
        doc.showMarkdown(reader.textDocument, area.text, {
            mono: Theme.mono, text: Theme.text, dim: Theme.textDim, accent: Theme.primary,
            line: Theme.outlineVariant, codeBackground: Theme.surfaceContainerHigh
        });
    }
    // The other view opens at the same place, in proportion
    function follow(from, to) {
        const range = from.contentHeight - from.height;
        const share = range > 0 ? from.contentY / range : 0;
        Qt.callLater(() => to.contentY = Math.max(0, share * (to.contentHeight - to.height)));
    }
    onShowReaderChanged: {
        if (showReader) {
            render();
            follow(flick, readerFlick);
            reader.forceActiveFocus();
        } else {
            follow(readerFlick, flick);
            area.forceActiveFocus();
        }
    }
    Connections {
        target: Theme
        function onChanged() { if (editor.showReader) editor.render(); }
    }

    SearchHighlighter {
        document: area.textDocument
        term: editor.term
        color: Qt.alpha(Theme.primary, 0.28)
        markdown: editor.markdown
        markerColor: Theme.outline
        accentColor: Theme.primary
        codeBackground: Theme.surfaceContainerHigh
        quoteColor: Theme.textDim
        monoFamily: Theme.mono
    }

    // Plain text and Markdown are text; scripts, config, data, logs and dotfiles are code
    function isCode(path) {
        const name = path.split("/").pop();
        const dot = name.lastIndexOf(".");
        if (dot === 0)
            return true;
        if (dot < 0)
            return false;
        const ext = name.slice(dot + 1).toLowerCase();
        return ["txt", "md", "markdown", "text", "rst"].indexOf(ext) < 0;
    }

    function load(path) {
        const text = doc.load(path);
        if (doc.error !== "")
            return false;
        code = isCode(path);
        area.text = text;
        area.textDocument.modified = false;
        area.cursorPosition = 0;
        return true;
    }

    function saveTo(path) {
        const fresh = doc.path === "";
        if (!doc.save(path, area.text))
            return false;
        area.textDocument.modified = false;
        notice = "";
        if (fresh)
            code = isCode(path);
        return true;
    }

    // An empty page waits without a cursor, so "Start writing" shows; typing still lands in it
    function takeFocus() {
        if (showReader)
            reader.forceActiveFocus();
        else if (blank && !code)
            editor.forceActiveFocus();
        else
            area.forceActiveFocus();
    }
    Keys.onPressed: event => {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return;
        const t = event.key === Qt.Key_Return || event.key === Qt.Key_Enter ? "\n"
                : event.key === Qt.Key_Tab ? "\t" : event.text;
        if (t === "")
            return;
        area.forceActiveFocus();
        area.insert(area.cursorPosition, t);
        event.accepted = true;
    }

    // Text kept from a run that ended without saving
    function restore(kept) {
        area.text = kept.text;
        area.textDocument.modified = true;
        doc.adopt(kept.id);
        notice = "recovered";
    }

    // Reads the file again, keeping the cursor and the scroll where they were
    function reload() {
        const pos = area.cursorPosition;
        const y = flick.contentY;
        if (!load(doc.path))
            return;
        area.cursorPosition = Math.min(pos, area.length);
        flick.contentY = Math.min(y, Math.max(0, flick.contentHeight - flick.height));
        notice = "";
    }

    // "changed", "removed" or "recovered": shown at the top of the text until dealt with
    property string notice: ""

    Connections {
        target: doc
        // Without changes of its own the tab just follows the file
        function onChangedOnDisk() {
            if (editor.modified)
                editor.notice = "changed";
            else
                editor.reload();
        }
        function onRemovedOnDisk() {
            editor.notice = "removed";
            area.textDocument.modified = true;
        }
    }

    // Unsaved text goes to disk a second after typing stops, and away once saved
    Timer {
        id: keepTimer
        interval: 1000
        onTriggered: if (editor.modified) doc.keep(area.text)
    }
    Connections {
        target: area
        function onTextChanged() {
            if (editor.modified)
                keepTimer.restart();
            if (editor.showReader)
                editor.render();
        }
        function onFontChanged() { if (editor.showReader) editor.render(); }
    }
    onModifiedChanged: {
        if (modified) {
            keepTimer.restart();
        } else {
            keepTimer.stop();
            doc.forget();
            if (notice === "recovered")
                notice = "";
        }
    }
    Component.onDestruction: doc.forget()

    Rectangle {
        id: card
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        // No box: the text sits on the window, as clean as it gets
        color: "transparent"
        clip: true

        RowLayout {
            anchors.fill: parent
            anchors.margins: 0
            spacing: 0

            Item {
                id: gutter
                visible: editor.numbers && !editor.showReader
                Layout.fillHeight: true
                Layout.preferredWidth: Math.max(3, String(area.lineCount).length + 1) * metrics.averageCharacterWidth + 18
                clip: true

                FontMetrics { id: metrics; font: area.font }

                property var lines: []
                function refresh() {
                    if (visible)
                        lines = doc.visibleLines(area.textDocument, flick.contentY - area.topPadding, flick.height);
                }
                onVisibleChanged: refresh()
                Connections {
                    target: flick
                    function onContentYChanged() { gutter.refresh(); }
                    function onHeightChanged() { gutter.refresh(); }
                }
                Connections {
                    target: area
                    function onTextChanged() { Qt.callLater(gutter.refresh); }
                    function onWidthChanged() { Qt.callLater(gutter.refresh); }
                    function onFontChanged() { Qt.callLater(gutter.refresh); }
                }

                Repeater {
                    model: gutter.lines
                    Text {
                        required property var modelData
                        width: gutter.width - 12
                        y: modelData.y + area.topPadding - flick.contentY
                        horizontalAlignment: Text.AlignRight
                        text: modelData.n
                        color: modelData.n === editor.line ? Theme.primary : Theme.outlineVariant
                        font: area.font
                    }
                }
            }

            Flickable {
                id: flick
                visible: !editor.showReader
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                // Scrolls on until the last line is at the top, as in Neovim and VS Code; on the
                // Flickable, as TextEdit stops drawing lines in a large bottom padding
                bottomMargin: Math.max(0, height - area.topPadding - area.bottomPadding - metrics.lineSpacing)

                // Text mode: a column of 65 characters in the middle, as in Omarchy's Write; it
                // narrows in a small window, keeping 20 characters and 48 px of room around it
                readonly property real column: Math.min(65 * metrics.averageCharacterWidth,
                    Math.max(360, width - 20 * metrics.averageCharacterWidth), Math.max(0, width - 48))
                readonly property real side: editor.wrap && !editor.numbers && editor.centered
                    ? (width - column) / 2 : 14

                TextArea.flickable: TextArea {
                    id: area
                    wrapMode: editor.wrap ? TextEdit.Wrap : TextEdit.NoWrap
                    textFormat: TextEdit.PlainText
                    selectByMouse: true
                    persistentSelection: true
                    tabStopDistance: metrics.averageCharacterWidth * 4
                    leftPadding: flick.side
                    rightPadding: flick.side
                    // Room above the text, more in a tall window
                    topPadding: editor.code ? 14 : Math.max(42, Math.round(editor.height * 0.05))
                    bottomPadding: 22
                    color: Theme.text
                    // The current match stands out from the others
                    selectionColor: editor.term !== "" ? Theme.primary : Theme.secondaryContainer
                    selectedTextColor: editor.term !== "" ? Theme.surface : Theme.text
                    font.family: editor.mono ? Theme.mono : editor.family
                    font.pointSize: editor.size
                    background: null

                    // An empty page says what it is for, until you click into it
                    Text {
                        visible: area.length === 0 && !editor.code && !area.activeFocus
                        x: area.leftPadding
                        y: area.topPadding
                        textFormat: Text.StyledText
                        text: "<font color='" + Theme.outlineVariant + "'>#</font> Start writing"
                        color: Theme.outline
                        font.family: area.font.family
                        font.pointSize: area.font.pointSize
                        font.bold: true
                    }
                    // TextEdit moves the delegate only when the cursor moves, so the caret
                    // follows the layout itself (mode switch, padding, font)
                    cursorDelegate: Item {
                        id: holder
                        Rectangle {
                            id: caret
                            width: 2
                            color: Theme.primary
                            property rect r: (area.leftPadding, area.rightPadding, area.topPadding, area.font, area.wrapMode,
                                              area.width, area.length, area.contentHeight, area.positionToRectangle(area.cursorPosition))
                            x: r.x - holder.x
                            y: r.y - holder.y
                            height: r.height
                            property bool on: true
                            opacity: on ? 1 : 0
                            // Solid while typing or moving, then blinks
                            Connections {
                                target: area
                                function onCursorPositionChanged() { caret.on = true; blink.restart(); }
                                function onTextChanged() { caret.on = true; blink.restart(); }
                            }
                            Timer {
                                id: blink
                                interval: 530
                                repeat: true
                                running: area.activeFocus
                                onTriggered: caret.on = !caret.on
                                onRunningChanged: caret.on = true
                            }
                        }
                    }

                    Behavior on leftPadding { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on rightPadding { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }

                // Scroll bars only while scrolling, so the page runs into the footer unbroken
                ScrollBar.vertical: ScrollBar {
                    id: vbar
                    policy: ScrollBar.AsNeeded
                    // Never shorter than a third of the track, also in a long file
                    minimumSize: 0.33
                    padding: 0
                    rightPadding: 2
                    // Wide and flat over a faint track, as in Omarchy's Write
                    contentItem: Rectangle {
                        implicitWidth: 12
                        radius: Theme.square ? 0 : 3
                        color: vbar.pressed ? Theme.primary : Theme.outlineVariant
                        opacity: vbar.active ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 300 } }
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }
                    background: Rectangle {
                        implicitWidth: 14
                        color: Theme.surfaceContainer
                        opacity: vbar.active ? 0.6 : 0
                        Behavior on opacity { NumberAnimation { duration: 300 } }
                    }
                }
                ScrollBar.horizontal: ScrollBar {
                    policy: editor.wrap ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded
                    contentItem: Rectangle {
                        implicitHeight: 12
                        radius: Theme.square ? 0 : 3
                        color: Theme.outlineVariant
                        opacity: parent.active ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 300 } }
                    }
                }
            }

            // Reading mode: the same column, the text rendered and read-only
            Flickable {
                id: readerFlick
                visible: editor.showReader
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                bottomMargin: 48
                // The column of text mode
                readonly property real column: Math.min(65 * metrics.averageCharacterWidth,
                    Math.max(360, width - 20 * metrics.averageCharacterWidth), Math.max(0, width - 48))
                readonly property real side: editor.centered ? (width - column) / 2 : 14

                TextArea.flickable: TextArea {
                    id: reader
                    readOnly: true
                    textFormat: TextEdit.RichText
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    leftPadding: readerFlick.side
                    rightPadding: readerFlick.side
                    topPadding: area.topPadding
                    bottomPadding: 22
                    color: Theme.text
                    selectionColor: Theme.secondaryContainer
                    selectedTextColor: Theme.text
                    font.family: editor.family
                    font.pointSize: editor.size
                    background: null
                    onLinkActivated: link => Qt.openUrlExternally(link)
                    HoverHandler {
                        cursorShape: reader.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.IBeamCursor
                    }
                }

                ScrollBar.vertical: ScrollBar {
                    id: rbar
                    policy: ScrollBar.AsNeeded
                    minimumSize: 0.33
                    padding: 0
                    rightPadding: 2
                    contentItem: Rectangle {
                        implicitWidth: 12
                        radius: Theme.square ? 0 : 3
                        color: rbar.pressed ? Theme.primary : Theme.outlineVariant
                        opacity: rbar.active ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 300 } }
                    }
                    background: Rectangle {
                        implicitWidth: 14
                        color: Theme.surfaceContainer
                        opacity: rbar.active ? 0.6 : 0
                        Behavior on opacity { NumberAnimation { duration: 300 } }
                    }
                }
            }
        }

        // The text fades out above the footer instead of stopping at an edge
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 48
            z: 1
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(Theme.page, 0) }
                GradientStop { position: 1; color: Theme.page }
            }
        }

        // Notice at the top of the text
        Rectangle {
            id: noticeBox
            visible: editor.notice !== ""
            anchors.top: parent.top
            anchors.topMargin: 12
            anchors.horizontalCenter: parent.horizontalCenter
            width: noticeRow.implicitWidth + 28
            height: 44
            radius: Theme.square ? 0 : 22
            color: Theme.surfaceContainerHighest
            border.width: Theme.square ? 2 : 1
            border.color: Theme.primary
            z: 2
            opacity: visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 160 } }

            Row {
                id: noticeRow
                anchors.centerIn: parent
                spacing: 6
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    rightPadding: 8
                    text: editor.notice === "changed" ? "Changed on disk by something else"
                        : editor.notice === "removed" ? "The file was deleted or moved"
                        : "Unsaved text brought back"
                    color: Theme.text
                    font.family: "Noto Sans"
                    font.pixelSize: 14
                }
                Chip {
                    visible: editor.notice === "changed"
                    text: "Reload"
                    highlighted: true
                    tip: "Read the file again; your changes here are dropped"
                    onClicked: editor.reload()
                }
                Chip {
                    visible: editor.notice === "changed"
                    text: "Keep mine"
                    filled: true
                    tip: "Keep this text; saving overwrites the file"
                    onClicked: editor.notice = ""
                }
                Chip {
                    visible: editor.notice === "removed"
                    text: "Save again"
                    highlighted: true
                    onClicked: { if (editor.saveTo(doc.path)) editor.notice = ""; }
                }
                Chip {
                    visible: editor.notice !== "changed"
                    text: "OK"
                    filled: true
                    onClicked: editor.notice = ""
                }
            }
        }
    }
}
