import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 980
    height: 680
    visible: true
    color: Theme.page
    title: current ? (current.modified ? "● " : "") + current.doc.name + " — Kaku" : "Kaku"

    // Font for text mode, shared by all tabs; code mode uses Yunagi's monospace font
    property string family: "Noto Sans"
    // Settings (the gear): line numbers per mode
    property bool textLines: false
    property bool codeLines: true
    property bool centered: true
    readonly property var fonts: [
        { family: "Noto Sans", label: "Noto Sans", note: "Default, clean and plain" },
        { family: "Noto Serif", label: "Noto Serif", note: "Serif for longer reading" },
        { family: "Liberation Serif", label: "Liberation Serif", note: "Same look and size as Times New Roman" },
        { family: "Adwaita Sans", label: "Adwaita Sans", note: "GNOME's font, rounder" }
    ]
    // Text size in points, as in Word (12 pt = 16 px); the same for every font
    readonly property int defaultSize: 12
    property int size: defaultSize
    // Ctrl+plus and Ctrl+minus zoom the whole page: the footer and the tabs grow with the text
    readonly property real zoom: size / defaultSize
    function px(n) { return Math.round(n * zoom); }

    function setSize(n) { size = Math.max(7, Math.min(32, n)); }

    // Choosing a text font leaves code mode
    function setFamily(f) {
        family = f;
        if (current)
            current.code = false;
    }

    // Remembered between runs, in ~/.config/kaku/kaku.conf
    Settings {
        property alias family: win.family
        property alias textLines: win.textLines
        property alias codeLines: win.codeLines
        property alias centered: win.centered
        property alias pointSize: win.size
        // Open files and the tab in front, for the next start
        property alias session: win.session
    }
    property string session: "{}"

    // Helper for the document calls that need no tab
    Document { id: helper }

    function saveSession() {
        const paths = [];
        let front = 0;
        for (let i = 0; i < tabs.count; i++) {
            const p = editorAt(i) ? editorAt(i).doc.path : "";
            if (p === "")
                continue;
            if (i === stack.currentIndex)
                front = paths.length;
            paths.push(p);
        }
        session = JSON.stringify({ paths: paths, front: front });
    }

    // itemAt() does not notify, so tabs being created or removed count as a change too
    property int tabItems: 0
    readonly property Editor current: tabItems >= 0 ? editors.itemAt(stack.currentIndex) : null
    // Closing the window closes the tabs one by one, asking about each unsaved one
    property bool quitting: false
    property int asking: -1

    ListModel { id: tabs }

    function editorAt(i) { return editors.itemAt(i); }

    function newTab(path) {
        tabs.append({ name: "Untitled", modified: false });
        const i = tabs.count - 1;
        stack.currentIndex = i;
        if (path)
            editorAt(i).load(path);
        Qt.callLater(() => editorAt(i) && editorAt(i).takeFocus());
        return i;
    }

    function open(path) {
        if (path === "") {
            if (!(current && current.blank))
                newTab();
            return;
        }
        for (let i = 0; i < tabs.count; i++) {
            if (editorAt(i).doc.path === path) {
                stack.currentIndex = i;
                return;
            }
        }
        if (current && current.blank)
            current.load(path);
        else
            newTab(path);
        if (ready)
            saveSession();
    }

    function save(i, then) {
        const e = editorAt(i);
        if (e.doc.path === "") {
            saveDialog.index = i;
            saveDialog.then = then || null;
            stack.currentIndex = i;
            saveDialog.open();
            return;
        }
        if (e.saveTo(e.doc.path) && then)
            then();
    }

    function closeTab(i) {
        if (editorAt(i).modified) {
            stack.currentIndex = i;
            asking = i;
            unsaved.open();
            return;
        }
        dropTab(i);
    }

    function dropTab(i) {
        tabs.remove(i);
        if (!quitting)
            saveSession();
        if (tabs.count === 0) {
            quitting = true;
            ready = false;
            Qt.quit();
            return;
        }
        stack.currentIndex = Math.min(i, tabs.count - 1);
        current.takeFocus();
        if (quitting)
            Qt.callLater(win.close);
    }

    onClosing: close => {
        // The session is what was open when closing began, before unsaved tabs are dealt with
        if (!quitting && tabs.count > 0)
            saveSession();
        for (let i = 0; i < tabs.count; i++) {
            if (editorAt(i).modified) {
                close.accepted = false;
                quitting = true;
                closeTab(i);
                return;
            }
        }
        // Closing for good: tearing down the tabs must not change the session
        ready = false;
    }

    // Start: last time's files, then text kept from a run that ended unsaved, then the files asked for
    Component.onCompleted: {
        let s = {};
        try { s = JSON.parse(session); } catch (e) {}
        for (const p of (s.paths || []))
            if (helper.exists(p))
                open(p);
        const front = Math.min(s.front || 0, Math.max(0, tabs.count - 1));
        for (const kept of helper.recovered()) {
            let e = null;
            for (let i = 0; i < tabs.count && kept.path !== ""; i++)
                if (editorAt(i).doc.path === kept.path)
                    e = editorAt(i);
            if (!e) {
                open(kept.path !== "" && helper.exists(kept.path) ? kept.path : "");
                e = current;
            }
            e.restore(kept);
        }
        stack.currentIndex = front;
        for (const f of app.files)
            open(f);
        if (tabs.count === 0)
            newTab();
        ready = true;
        current.takeFocus();
    }
    property bool ready: false

    // Another start of the editor: its files open here as tabs, or a new tab
    Connections {
        target: app
        function onOpenRequested(files) {
            if (files.length === 0)
                win.newTab();
            for (const f of files)
                win.open(f);
            win.raise();
            win.requestActivate();
            app.focusWindow();
        }
    }
    onCurrentChanged: if (ready) saveSession()

    Shortcut { sequences: ["Ctrl+T", "Ctrl+N"]; onActivated: win.newTab() }
    Shortcut { sequence: "Ctrl+O"; onActivated: openDialog.open() }
    Shortcut { sequence: "Ctrl+S"; onActivated: win.save(stack.currentIndex) }
    Shortcut {
        sequence: "Ctrl+Shift+S"
        onActivated: { saveDialog.index = stack.currentIndex; saveDialog.then = null; saveDialog.open(); }
    }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.closeTab(stack.currentIndex) }
    Shortcut { sequence: "Ctrl+Q"; onActivated: win.close() }
    Shortcut { sequence: "Ctrl+Tab"; onActivated: stack.currentIndex = (stack.currentIndex + 1) % tabs.count }
    Shortcut { sequence: "Ctrl+Shift+Tab"; onActivated: stack.currentIndex = (stack.currentIndex + tabs.count - 1) % tabs.count }
    Shortcut { sequence: "Ctrl+F"; onActivated: bar.toggle(false) }
    Shortcut { sequence: "Ctrl+H"; onActivated: bar.toggle(true) }
    Shortcut { sequence: "F3"; onActivated: bar.next(false) }
    Shortcut { sequence: "Shift+F3"; onActivated: bar.next(true) }
    Shortcut { sequences: ["Ctrl++", "Ctrl+="]; onActivated: win.setSize(win.size + 1) }
    Shortcut { sequence: "Ctrl+-"; onActivated: win.setSize(win.size - 1) }
    Shortcut { sequence: "Ctrl+0"; onActivated: win.setSize(win.defaultSize) }
    Shortcut { sequence: "Alt+C"; onActivated: if (win.current) win.current.code = !win.current.code }
    Shortcut { sequence: "Alt+R"; onActivated: if (win.current && win.current.markdown) win.current.reading = !win.current.reading }
    Repeater {
        model: 9
        Item {
            required property int index
            Shortcut {
                sequence: "Alt+" + (index + 1)
                onActivated: if (index < tabs.count) stack.currentIndex = index
            }
        }
    }

    FileDialog {
        id: openDialog
        fileMode: FileDialog.OpenFiles
        currentFolder: current && current.doc.folder !== "" ? "file://" + current.doc.folder : ""
        onAccepted: {
            for (const f of selectedFiles)
                win.open(win.current.doc.toLocal(f));
        }
    }

    FileDialog {
        id: saveDialog
        property int index: -1
        property var then: null
        fileMode: FileDialog.SaveFile
        currentFolder: current && current.doc.folder !== "" ? "file://" + current.doc.folder : ""
        onAccepted: {
            const e = win.editorAt(index);
            if (e.saveTo(e.doc.toLocal(selectedFile)) && then)
                then();
        }
        onRejected: win.quitting = false
    }

    // A settings row: name, a short note, and a switch
    component Toggle: Rectangle {
        id: toggle
        property string label
        property string note
        property bool checked
        signal toggled()
        width: parent ? parent.width : 0
        height: 52
        radius: Theme.square ? 0 : 10
        color: toggleHover.hovered ? Theme.surfaceContainerHighest : "transparent"
        Behavior on color { ColorAnimation { duration: 100 } }
        HoverHandler { id: toggleHover }
        TapHandler { onTapped: toggle.toggled() }
        Column {
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                text: toggle.label
                color: Theme.text
                font.family: "Noto Sans"
                font.pixelSize: 14
            }
            Text {
                text: toggle.note
                color: Theme.textDim
                font.family: Theme.mono
                font.pixelSize: 11
            }
        }
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            height: 22
            radius: Theme.square ? 0 : 11
            color: toggle.checked ? Theme.primary : Theme.surfaceContainerHighest
            border.width: toggle.checked ? 0 : 1
            border.color: Theme.outlineVariant
            Behavior on color { ColorAnimation { duration: 140 } }
            Rectangle {
                width: 16
                height: 16
                radius: Theme.square ? 0 : 8
                anchors.verticalCenter: parent.verticalCenter
                x: toggle.checked ? parent.width - width - 3 : 3
                color: toggle.checked ? Theme.surface : Theme.outline
                Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            }
        }
    }

    // A button in the unsaved dialog: takes Tab focus, filled while focused; Enter or Space presses it
    component AskButton: Button {
        id: ask
        flat: true
        focusPolicy: Qt.StrongFocus
        font.family: Theme.mono
        font.pixelSize: 14
        padding: 0
        leftPadding: 18
        rightPadding: 18
        implicitHeight: 38
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        contentItem: Text {
            text: ask.text
            font: ask.font
            color: ask.activeFocus ? Theme.surface : Theme.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: Theme.square ? 0 : height / 2
            color: ask.activeFocus ? Theme.primary
                 : ask.hovered ? Theme.surfaceContainerHighest
                 : Theme.surfaceContainer
            border.width: ask.activeFocus ? 0 : 1
            border.color: Theme.outlineVariant
            Behavior on color { ColorAnimation { duration: 120 } }
        }
    }

    Popup {
        id: unsaved
        anchors.centerIn: parent
        modal: true
        focus: true
        padding: 28
        closePolicy: Popup.CloseOnEscape
        onOpened: saveButton.forceActiveFocus()
        onClosed: { win.asking = -1; if (win.current) win.current.takeFocus(); }
        background: Rectangle {
            color: Theme.surfaceContainerHigh
            radius: Theme.square ? 0 : 18
            border.width: Theme.square ? 2 : 1
            border.color: Theme.square ? Theme.primary : Theme.outlineVariant
        }
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.55) }
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 140 }
            NumberAnimation { property: "scale"; from: 0.94; to: 1; duration: 160; easing.type: Easing.OutCubic }
        }
        contentItem: ColumnLayout {
            spacing: 8
            Text {
                text: "Unsaved changes"
                color: Theme.primary
                font.family: Theme.mono
                font.pixelSize: 13
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 1.5
            }
            Text {
                text: "Save " + (win.asking >= 0 ? tabs.get(win.asking).name : "") + " before closing?"
                color: Theme.text
                font.family: "Noto Sans"
                font.pixelSize: 22
                font.weight: Font.Medium
                wrapMode: Text.Wrap
                Layout.maximumWidth: 460
            }
            Text {
                text: "Your changes are lost if you don't save."
                color: Theme.textDim
                font.family: "Noto Sans"
                font.pixelSize: 15
                Layout.bottomMargin: 18
            }
            RowLayout {
                spacing: 10
                Layout.alignment: Qt.AlignRight
                AskButton {
                    id: saveButton
                    text: "Save"
                    KeyNavigation.tab: cancelButton
                    KeyNavigation.backtab: dontSaveButton
                    KeyNavigation.right: cancelButton
                    onClicked: { const i = win.asking; unsaved.close(); win.save(i, () => win.dropTab(i)); }
                }
                AskButton {
                    id: cancelButton
                    text: "Cancel"
                    KeyNavigation.tab: dontSaveButton
                    KeyNavigation.backtab: saveButton
                    KeyNavigation.left: saveButton
                    KeyNavigation.right: dontSaveButton
                    onClicked: { win.quitting = false; unsaved.close(); }
                }
                AskButton {
                    id: dontSaveButton
                    text: "Don't save"
                    KeyNavigation.tab: saveButton
                    KeyNavigation.backtab: cancelButton
                    KeyNavigation.left: cancelButton
                    onClicked: { const i = win.asking; unsaved.close(); win.dropTab(i); }
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Tabs on their own row, sharing the width
        ListView {
            id: tabBar
            // Only with two or more files open
            visible: tabs.count > 1
            Layout.topMargin: 10
            Layout.fillWidth: true
            Layout.preferredHeight: win.px(28)
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            Layout.bottomMargin: 8
            orientation: ListView.Horizontal
            spacing: 4
            clip: true
            model: tabs
            currentIndex: stack.currentIndex
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 160
            readonly property real tabWidth: Math.max(140, (width - spacing * (count - 1)) / Math.max(1, count))
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 } }
            displaced: Transition { NumberAnimation { property: "x"; duration: 160; easing.type: Easing.OutCubic } }

            delegate: Rectangle {
                id: tab
                required property int index
                required property string name
                required property bool modified
                readonly property bool active: index === stack.currentIndex
                width: tabBar.tabWidth
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                height: win.px(26)
                radius: Theme.square ? 0 : 10
                color: active ? Theme.surfaceContainerHigh : hover.hovered ? Theme.surfaceContainer : "transparent"
                border.width: active ? (Theme.square ? 2 : 1.5) : 0
                border.color: Theme.primary
                Behavior on color { ColorAnimation { duration: 120 } }

                HoverHandler { id: hover }
                TapHandler { onTapped: { stack.currentIndex = tab.index; win.current.takeFocus(); } }
                TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: win.closeTab(tab.index) }

                Text {
                    id: label
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: close.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignLeft
                    text: tab.name
                    elide: Text.ElideRight
                    color: tab.active ? Theme.text : Theme.textDim
                    font.family: Theme.mono
                    font.pixelSize: win.px(12)
                }

                // Unsaved dot, a cross on hover
                Item {
                    id: close
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    height: 20
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.square ? 0 : 10
                        color: closeHover.hovered ? Theme.surfaceContainerHighest : "transparent"
                    }
                    Rectangle {
                        visible: tab.modified && !hover.hovered
                        anchors.centerIn: parent
                        width: 8; height: 8; radius: 4
                        color: Theme.primary
                    }
                    Text {
                        visible: hover.hovered || (tab.active && !tab.modified)
                        anchors.centerIn: parent
                        text: "×"
                        color: closeHover.hovered ? Theme.primary : Theme.outline
                        font.pixelSize: 16
                    }
                    HoverHandler { id: closeHover }
                    TapHandler { onTapped: win.closeTab(tab.index) }
                }
            }
        }

        StackLayout {
            id: stack
            Layout.fillWidth: true
            Layout.fillHeight: true

            Repeater {
                id: editors
                model: tabs
                onItemAdded: win.tabItems++
                onItemRemoved: win.tabItems++
                Editor {
                    required property int index
                    family: win.family
                    size: win.size
                    textLines: win.textLines
                    codeLines: win.codeLines
                    centered: win.centered
                    term: index === stack.currentIndex ? bar.term : ""
                    onModifiedChanged: tabs.setProperty(index, "modified", modified)
                    Connections {
                        target: doc
                        function onPathChanged() {
                            tabs.setProperty(index, "name", doc.name);
                            if (win.ready)
                                win.saveSession();
                        }
                    }
                }
            }
        }

        Bar {
            id: bar
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            Layout.topMargin: 8
            area: win.current ? win.current.area : null
            doc: win.current ? win.current.doc : null
            onDone: win.current.takeFocus()
        }

        // Footer: errors, counts and the switches
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: win.px(52)
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            spacing: 2

            // Save, open and font as icons, and the text size beside them
            Chip {
                text: "\ueb4b"
                font.pixelSize: win.px(20)
                implicitWidth: win.px(40)
                leftPadding: 0
                rightPadding: 0
                tip: "Save  ·  Ctrl+S\nSave as  ·  Ctrl+Shift+S"
                onClicked: win.save(stack.currentIndex)
            }
            Chip {
                text: "\ueaf7"
                font.pixelSize: win.px(20)
                implicitWidth: win.px(40)
                leftPadding: 0
                rightPadding: 0
                tip: "Open files  ·  Ctrl+O"
                onClicked: openDialog.open()
            }
            Chip {
                id: fontChip
                // An A in the font the text is in
                text: "A"
                font.family: win.current && win.current.code ? Theme.mono : win.family
                font.pixelSize: win.px(20)
                implicitWidth: win.px(40)
                leftPadding: 0
                rightPadding: 0
                on: fontMenu.opened
                tip: fontMenu.opened ? "" : "Font: " + (win.current && win.current.code ? Theme.mono : win.family)
                onClicked: fontMenu.opened ? fontMenu.close() : fontMenu.open()

                Popup {
                    id: fontMenu
                    width: 330
                    x: 0
                    y: -height - 8
                    padding: 6
                    onClosed: if (win.current) win.current.takeFocus()
                    background: Rectangle {
                        color: Theme.surfaceContainerHigh
                        radius: Theme.square ? 0 : 14
                        border.width: Theme.square ? 2 : 1
                        border.color: Theme.square ? Theme.primary : Theme.outlineVariant
                    }
                    enter: Transition {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 }
                        NumberAnimation { property: "y"; from: -fontMenu.height + 4; to: -fontMenu.height - 8; duration: 160; easing.type: Easing.OutCubic }
                    }
                    contentItem: Column {
                        spacing: 2
                        Text {
                            text: "FONT"
                            color: Theme.primary
                            font.family: Theme.mono
                            font.pixelSize: 11
                            font.letterSpacing: 1.5
                            leftPadding: 10
                            topPadding: 6
                            bottomPadding: 6
                        }
                        Repeater {
                            model: win.fonts
                            Rectangle {
                                id: row
                                required property var modelData
                                readonly property bool chosen: win.family === modelData.family && !(win.current && win.current.code)
                                width: fontMenu.availableWidth
                                height: 54
                                radius: Theme.square ? 0 : 10
                                color: chosen ? Theme.secondaryContainer : rowHover.hovered ? Theme.surfaceContainerHighest : "transparent"
                                Behavior on color { ColorAnimation { duration: 100 } }
                                HoverHandler { id: rowHover }
                                TapHandler { onTapped: { win.setFamily(row.modelData.family); fontMenu.close(); } }
                                Column {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2
                                    Text {
                                        text: row.modelData.label
                                        color: Theme.text
                                        font.family: row.modelData.family
                                        font.pixelSize: 17
                                    }
                                    Text {
                                        text: row.modelData.note
                                        color: Theme.textDim
                                        font.family: Theme.mono
                                        font.pixelSize: 11
                                    }
                                }
                                Text {
                                    visible: row.chosen
                                    anchors.right: parent.right
                                    anchors.rightMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "\u2713"
                                    color: Theme.primary
                                    font.pixelSize: 16
                                }
                            }
                        }
                    }
                }
            }
            Text {
                text: win.size + " pt"
                color: Theme.outline
                font.family: Theme.mono
                font.pixelSize: win.px(14)
                leftPadding: 6
                rightPadding: 10
                HoverHandler { id: sizeHover }
                ToolTip.visible: sizeHover.hovered
                ToolTip.delay: 500
                ToolTip.text: "Text size: Ctrl+plus, Ctrl+minus, Ctrl+0 back to " + win.defaultSize + " pt"
            }
            // An error replaces the path while there is one
            Text {
                id: errText
                visible: text !== ""
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: win.current ? win.current.doc.error : ""
                color: Theme.primary
                font.family: Theme.mono
                font.pixelSize: win.px(12)
                elide: Text.ElideRight
            }
            Item { Layout.fillWidth: true; visible: !errText.visible }
            Text {
                text: win.current ? win.current.words + " words" : ""
                color: Theme.outline
                font.family: Theme.mono
                font.pixelSize: win.px(14)
                rightPadding: 10
            }
            Chip {
                visible: win.current !== null && win.current.markdown
                text: "Read"
                font.pixelSize: win.px(14)
                on: win.current !== null && win.current.reading
                tip: "Reading mode for this tab: the Markdown rendered,\nheadings, code and tables without their marks  ·  Alt+R"
                onClicked: if (win.current) win.current.reading = !win.current.reading
            }
            Chip {
                text: "Code"
                font.pixelSize: win.px(14)
                on: win.current !== null && win.current.code
                tip: "Code mode for this tab: monospace font, line numbers,\nlong lines not wrapped. On by itself for scripts,\nconfig and other non-text files  ·  Alt+C"
                onClicked: if (win.current) win.current.code = !win.current.code
            }
            // Settings
            Chip {
                id: gear
                text: "\uf013"
                on: settings.opened
                implicitWidth: win.px(40)
                leftPadding: 0
                rightPadding: 0
                font.pixelSize: win.px(18)
                tip: settings.opened ? "" : "Settings"
                onClicked: settings.opened ? settings.close() : settings.open()

                Popup {
                    id: settings
                    width: 340
                    x: gear.width - width
                    y: -height - 8
                    padding: 6
                    onClosed: if (win.current) win.current.takeFocus()
                    background: Rectangle {
                        color: Theme.surfaceContainerHigh
                        radius: Theme.square ? 0 : 14
                        border.width: Theme.square ? 2 : 1
                        border.color: Theme.square ? Theme.primary : Theme.outlineVariant
                    }
                    enter: Transition {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 }
                        NumberAnimation { property: "y"; from: -settings.height + 4; to: -settings.height - 8; duration: 160; easing.type: Easing.OutCubic }
                    }
                    contentItem: Column {
                        spacing: 2
                        // The file: where it is, and its folder in Files
                        Text {
                            visible: fileRow.visible
                            text: "FILE"
                            color: Theme.primary
                            font.family: Theme.mono
                            font.pixelSize: 11
                            font.letterSpacing: 1.5
                            leftPadding: 10
                            topPadding: 6
                            bottomPadding: 4
                        }
                        Item {
                            id: fileRow
                            visible: win.current !== null && win.current.doc.path !== ""
                            width: parent.width
                            height: 44
                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                anchors.right: folderButton.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: win.current ? win.current.doc.path.replace(/^\/home\/[^/]+/, "~") : ""
                                color: Theme.text
                                font.family: Theme.mono
                                font.pixelSize: 12
                                wrapMode: Text.WrapAnywhere
                                maximumLineCount: 2
                                elide: Text.ElideLeft
                            }
                            Chip {
                                id: folderButton
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\ueaf7"
                                filled: true
                                font.pixelSize: 15
                                implicitWidth: 32
                                leftPadding: 0
                                rightPadding: 0
                                tip: "Show the folder in Files"
                                onClicked: { Qt.openUrlExternally("file://" + win.current.doc.folder); settings.close(); }
                            }
                        }
                        Rectangle {
                            visible: fileRow.visible
                            width: parent.width
                            height: 1
                            color: Theme.outlineVariant
                        }
                        Text {
                            text: "LINE NUMBERS"
                            color: Theme.primary
                            font.family: Theme.mono
                            font.pixelSize: 11
                            font.letterSpacing: 1.5
                            leftPadding: 10
                            topPadding: 6
                            bottomPadding: 6
                        }
                        Toggle {
                            label: "In text mode"
                            note: "Notes, .txt and .md"
                            checked: win.textLines
                            onToggled: win.textLines = !win.textLines
                        }
                        Toggle {
                            label: "In code mode"
                            note: "Scripts and config files"
                            checked: win.codeLines
                            onToggled: win.codeLines = !win.codeLines
                        }
                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Theme.outlineVariant
                        }
                        Text {
                            text: "TEXT COLUMN"
                            color: Theme.primary
                            font.family: Theme.mono
                            font.pixelSize: 11
                            font.letterSpacing: 1.5
                            leftPadding: 10
                            topPadding: 8
                            bottomPadding: 6
                        }
                        Toggle {
                            label: "Centered"
                            note: "A column of about 65 characters;\noff, text fills the full width"
                            height: 62
                            checked: win.centered
                            onToggled: win.centered = !win.centered
                        }
                    }
                }
            }

        }
    }
}
