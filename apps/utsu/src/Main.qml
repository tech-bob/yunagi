import QtCore
import QtQuick
import Utsu

// The overlay: the frozen screen to choose from, then the chosen part to mark up in place.
Window {
    id: win
    visible: false
    color: "transparent"
    title: "Utsu"
    width: Screen.width
    height: Screen.height

    readonly property rect area: Snap.shotRect
    readonly property bool fileMode: Snap.mode === "file"
    // 0: choosing what to take; 1: marking it up
    property int stage: fileMode ? 1 : 0
    property rect sel: fileMode ? Snap.shotRect : Qt.rect(0, 0, 0, 0)
    property string tool: "arrow"
    readonly property var inks: ["#ff4d4f", "#ffb02e", "#ffe14d", "#3ddc84", "#4da3ff", "#ffffff", "#111111"]
    property color ink: inks[0]
    // Line width for arrow, rectangle, pen and highlighter, block size for hiding: a factor of the normal
    readonly property real minSize: 0.25
    readonly property real maxSize: 4
    // The marks, in overlay coordinates: arrow, rect, pen, marker, text, number, redact
    property var marks: []
    property var past: []
    property var future: []
    property int picked: -1
    property var draft: null
    property bool busy: false
    // Text recognition: "", "busy", "done" or "error"
    property string ocrState: ""
    property string ocrText: ""

    // While choosing: the pointer, a drag under way, and what a click would take
    property point pointer: fileMode ? Qt.point(-1, -1) : Snap.cursor
    property bool dragging: false
    property point from: Qt.point(0, 0)
    readonly property rect hovered: windowAt(pointer.x, pointer.y)
    readonly property rect lit: stage === 1 ? sel : dragging ? norm(from.x, from.y, pointer.x, pointer.y) : hovered

    function norm(x1, y1, x2, y2) {
        return Qt.rect(Math.min(x1, x2), Math.min(y1, y2), Math.abs(x2 - x1), Math.abs(y2 - y1));
    }

    function clip(r) {
        const x1 = Math.max(r.x, area.x), y1 = Math.max(r.y, area.y);
        const x2 = Math.min(r.x + r.width, area.x + area.width), y2 = Math.min(r.y + r.height, area.y + area.height);
        return Qt.rect(x1, y1, Math.max(0, x2 - x1), Math.max(0, y2 - y1));
    }

    function inside(r, x, y) {
        return x >= r.x && y >= r.y && x < r.x + r.width && y < r.y + r.height;
    }

    // The topmost window under the pointer, or the whole screen in smart mode
    function windowAt(x, y) {
        if (Snap.mode === "region" || x < 0)
            return Qt.rect(0, 0, 0, 0);
        for (const w of Snap.windows)
            if (inside(w, x, y))
                return clip(Qt.rect(w.x, w.y, w.width, w.height));
        return Snap.mode === "window" ? Qt.rect(0, 0, 0, 0) : area;
    }

    // Taken at once: to the clipboard and the folder, with the card in the corner to edit it
    function choose(r) {
        if (r.width < 2 || r.height < 2)
            return;
        if (Snap.mode === "text") {
            // Read as text: the overlay goes, Utsu quits once the text is copied
            win.visible = false;
            Snap.readPart(r);
            return;
        }
        Snap.take(r);
        Qt.quit();
    }

    property bool shelf: true

    // The shortcut guide in the bottom left corner; ? turns it on and off, kept between runs
    Settings {
        id: settings
        property bool guide: true
        property real lineSize: 1
    }

    // Every change to the marks goes through here, so it can be undone
    function commit(list) {
        past = past.concat([marks]);
        future = [];
        marks = list;
    }

    function undo() {
        if (past.length === 0)
            return;
        future = future.concat([marks]);
        marks = past[past.length - 1];
        past = past.slice(0, -1);
        picked = -1;
    }

    function redo() {
        if (future.length === 0)
            return;
        past = past.concat([marks]);
        marks = future[future.length - 1];
        future = future.slice(0, -1);
        picked = -1;
    }

    function bounds(m) {
        if (m.type === "pen" || m.type === "marker") {
            let x1 = 1e9, y1 = 1e9, x2 = -1e9, y2 = -1e9;
            for (const p of m.pts) {
                x1 = Math.min(x1, p[0]); y1 = Math.min(y1, p[1]);
                x2 = Math.max(x2, p[0]); y2 = Math.max(y2, p[1]);
            }
            const pad = (m.type === "marker" ? 10 : 3) * (m.size || 1);
            return Qt.rect(x1 - pad, y1 - pad, x2 - x1 + 2 * pad, y2 - y1 + 2 * pad);
        }
        if (m.type === "number")
            return Qt.rect(m.x1 - 15, m.y1 - 15, 30, 30);
        if (m.type === "text")
            return Qt.rect(m.x1, m.y1, m.w || 20, 30);
        return norm(m.x1, m.y1, m.x2, m.y2);
    }

    function hit(x, y) {
        for (let i = marks.length - 1; i >= 0; i--) {
            const b = bounds(marks[i]);
            if (inside(Qt.rect(b.x - 6, b.y - 6, b.width + 12, b.height + 12), x, y))
                return i;
        }
        return -1;
    }

    function moved(m, dx, dy) {
        const n = Object.assign({}, m);
        n.x1 += dx; n.y1 += dy;
        if ("x2" in n) { n.x2 += dx; n.y2 += dy; }
        if (n.pts) n.pts = n.pts.map(p => [p[0] + dx, p[1] + dy]);
        return n;
    }

    function setInk(c) {
        ink = c;
        if (picked >= 0) {
            const list = marks.slice();
            list[picked] = Object.assign({}, list[picked], { color: c.toString() });
            commit(list);
        }
    }

    function sizable() {
        return picked >= 0 && ["arrow", "rect", "pen", "marker", "redact"].includes(marks[picked].type);
    }

    // live: the slider is being dragged, and its start was already kept for undo
    function setSize(v, live) {
        settings.lineSize = Math.round(Math.max(minSize, Math.min(maxSize, v)) * 20) / 20;
        if (sizable()) {
            const list = marks.slice();
            list[picked] = Object.assign({}, list[picked], { size: settings.lineSize });
            if (live) marks = list;
            else commit(list);
        }
    }

    function remove() {
        if (picked < 0)
            return;
        commit(marks.filter((m, i) => i !== picked));
        picked = -1;
    }

    function nextNumber() {
        return marks.filter(m => m.type === "number").length + 1;
    }

    // Renders the chosen part at the screen's own pixels and hands it on
    function finish(copy, save) {
        if (busy || stage !== 1)
            return;
        typing.commit();
        picked = -1;
        busy = true;
        page.grabToImage(r => {
            const f = Snap.scratch("out.png");
            r.saveToFile(f);
            Snap.deliver(f, copy, save);
            Qt.quit();
        }, Qt.size(Math.round(sel.width * Snap.scale), Math.round(sel.height * Snap.scale)));
    }

    function readText() {
        if (stage !== 1)
            return;
        if (!Snap.ocrReady) {
            ocrState = "error";
            ocrText = "Text recognition needs tesseract: sudo pacman -S tesseract tesseract-data-eng tesseract-data-swe";
            return;
        }
        typing.commit();
        picked = -1;
        ocrState = "busy";
        page.grabToImage(r => {
            const f = Snap.scratch("ocr.png");
            r.saveToFile(f);
            Snap.ocr(f);
        }, Qt.size(Math.round(sel.width * Snap.scale), Math.round(sel.height * Snap.scale)));
    }

    Connections {
        target: Snap
        function onOcrDone(text, error) {
            win.ocrState = error !== "" ? "error" : "done";
            win.ocrText = error !== "" ? error : text !== "" ? text : "No text found";
        }
    }

    onMarksChanged: canvas.requestPaint()
    onDraftChanged: canvas.requestPaint()
    onSelChanged: canvas.requestPaint()

    Item {
        id: root
        anchors.fill: parent
        focus: true

        Keys.onPressed: e => {
            const ctrl = e.modifiers & Qt.ControlModifier;
            if (e.key === Qt.Key_Escape) {
                if (win.ocrState !== "") win.ocrState = "";
                else if (win.picked >= 0) win.picked = -1;
                else Qt.quit();
            } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                if (win.stage === 0) win.choose(win.hovered.width > 0 ? win.hovered : win.area);
                else win.finish(true, true);
            } else if (e.text === "?" || e.key === Qt.Key_F1) settings.guide = !settings.guide;
            else if (e.key === Qt.Key_Space && win.stage === 0) win.shelf = !win.shelf;
            else if (ctrl && e.key === Qt.Key_C) win.finish(true, false);
            else if (ctrl && e.key === Qt.Key_S) win.finish(false, true);
            else if (ctrl && (e.key === Qt.Key_Y || (e.key === Qt.Key_Z && (e.modifiers & Qt.ShiftModifier)))) win.redo();
            else if (ctrl && e.key === Qt.Key_Z) win.undo();
            else if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) win.remove();
            else if (win.stage === 1 && !ctrl) {
                const tools = { V: "select", A: "arrow", R: "rect", P: "pen", H: "marker", T: "text", N: "number", X: "redact" };
                const k = e.text.toUpperCase();
                if (k in tools) win.tool = tools[k];
                else if (k === "O") win.readText();
                else if (k >= "1" && k <= "7") win.setInk(win.inks[Number(k) - 1]);
                else if (k === "-") win.setSize(settings.lineSize - 0.25);
                else if (k === "+" || k === "=") win.setSize(settings.lineSize + 0.25);
                else return;
            } else
                return;
            e.accepted = true;
        }

        // The screen as it was
        Image {
            id: shot
            x: win.area.x
            y: win.area.y
            width: win.area.width
            height: win.area.height
            source: Snap.shot
            cache: false
            smooth: Snap.scale !== 1
            mipmap: win.fileMode
        }

        // Everything but the lit part dims
        Repeater {
            model: [
                Qt.rect(0, 0, win.width, win.lit.y),
                Qt.rect(0, win.lit.y + win.lit.height, win.width, win.height - win.lit.y - win.lit.height),
                Qt.rect(0, win.lit.y, win.lit.x, win.lit.height),
                Qt.rect(win.lit.x + win.lit.width, win.lit.y, win.width - win.lit.x - win.lit.width, win.lit.height)
            ]
            Rectangle {
                required property var modelData
                x: modelData.x
                y: modelData.y
                width: Math.max(0, modelData.width)
                height: Math.max(0, modelData.height)
                color: Qt.alpha("#000000", win.fileMode ? 0.6 : 0.45)
            }
        }

        // The chosen part with its marks: also what is copied and saved
        Item {
            id: page
            visible: win.stage === 1
            x: win.sel.x
            y: win.sel.y
            width: win.sel.width
            height: win.sel.height
            clip: true

            Image {
                x: win.area.x - win.sel.x
                y: win.area.y - win.sel.y
                width: win.area.width
                height: win.area.height
                source: Snap.shot
                cache: false
                smooth: Snap.scale !== 1
                mipmap: win.fileMode
            }

            // Redactions: the picture under them in big blocks
            Repeater {
                model: win.marks.concat(win.draft ? [win.draft] : []).filter(m => m.type === "redact")
                Item {
                    id: blocks
                    required property var modelData
                    readonly property rect r: win.norm(modelData.x1, modelData.y1, modelData.x2, modelData.y2)
                    x: r.x - win.sel.x
                    y: r.y - win.sel.y
                    width: Math.max(1, r.width)
                    height: Math.max(1, r.height)
                    clip: true

                    Item {
                        width: parent.width
                        height: parent.height
                        layer.enabled: true
                        layer.smooth: false
                        layer.textureSize: Qt.size(Math.max(1, Math.round(width / (14 * (blocks.modelData.size || 1)))), Math.max(1, Math.round(height / (14 * (blocks.modelData.size || 1)))))

                        Image {
                            x: win.area.x - blocks.r.x
                            y: win.area.y - blocks.r.y
                            width: win.area.width
                            height: win.area.height
                            source: Snap.shot
                            smooth: true
                        }
                    }
                }
            }

            Canvas {
                id: canvas
                anchors.fill: parent
                renderStrategy: Canvas.Cooperative

                function arrow(ctx, m) {
                    const dx = m.x2 - m.x1, dy = m.y2 - m.y1, len = Math.hypot(dx, dy);
                    if (len < 1)
                        return;
                    const s = m.size || 1;
                    const ux = dx / len, uy = dy / len, head = Math.min(24 * Math.sqrt(s), len * 0.6), half = head * 0.55;
                    const bx = m.x2 - ux * head, by = m.y2 - uy * head;
                    ctx.lineWidth = 5 * s;
                    ctx.beginPath();
                    ctx.moveTo(m.x1, m.y1);
                    ctx.lineTo(bx + ux * 2, by + uy * 2);
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.moveTo(m.x2, m.y2);
                    ctx.lineTo(bx - uy * half, by + ux * half);
                    ctx.lineTo(bx + uy * half, by - ux * half);
                    ctx.closePath();
                    ctx.fill();
                }

                function path(ctx, pts) {
                    ctx.beginPath();
                    ctx.moveTo(pts[0][0], pts[0][1]);
                    for (let i = 1; i < pts.length; i++)
                        ctx.lineTo(pts[i][0], pts[i][1]);
                    if (pts.length === 1)
                        ctx.lineTo(pts[0][0] + 0.1, pts[0][1]);
                    ctx.stroke();
                }

                function light(c) {
                    const q = Qt.color(c);
                    return 0.299 * q.r + 0.587 * q.g + 0.114 * q.b > 0.6;
                }

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.translate(-win.sel.x, -win.sel.y);
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    for (const m of win.marks.concat(win.draft ? [win.draft] : [])) {
                        ctx.globalAlpha = 1;
                        ctx.strokeStyle = m.color;
                        ctx.fillStyle = m.color;
                        if (m.type === "arrow")
                            arrow(ctx, m);
                        else if (m.type === "rect") {
                            ctx.lineWidth = 4 * (m.size || 1);
                            const r = win.norm(m.x1, m.y1, m.x2, m.y2);
                            ctx.strokeRect(r.x, r.y, r.width, r.height);
                        } else if (m.type === "pen") {
                            ctx.lineWidth = 4 * (m.size || 1);
                            path(ctx, m.pts);
                        } else if (m.type === "marker") {
                            ctx.globalAlpha = 0.4;
                            ctx.lineWidth = 18 * (m.size || 1);
                            ctx.lineCap = "butt";
                            path(ctx, m.pts);
                            ctx.lineCap = "round";
                        } else if (m.type === "number") {
                            ctx.beginPath();
                            ctx.arc(m.x1, m.y1, 14, 0, 2 * Math.PI);
                            ctx.fill();
                            ctx.fillStyle = light(m.color) ? "#111111" : "#ffffff";
                            ctx.font = "bold 15px 'Noto Sans'";
                            ctx.textAlign = "center";
                            ctx.textBaseline = "middle";
                            ctx.fillText(m.n, m.x1, m.y1 + 1);
                        } else if (m.type === "text") {
                            ctx.font = "600 22px 'Noto Sans'";
                            ctx.textAlign = "left";
                            ctx.textBaseline = "top";
                            ctx.lineWidth = 4;
                            ctx.strokeStyle = light(m.color) ? "#111111" : "#ffffff";
                            ctx.strokeText(m.text, m.x1, m.y1 + 2);
                            ctx.fillText(m.text, m.x1, m.y1 + 2);
                        }
                    }
                }
            }
        }

        // The frame around what is lit
        Rectangle {
            visible: win.lit.width > 0
            x: win.lit.x - 1
            y: win.lit.y - 1
            width: win.lit.width + 2
            height: win.lit.height + 2
            color: "transparent"
            border.color: Theme.primary
            border.width: win.stage === 1 || win.dragging ? 1 : 2
        }

        // Guides through the pointer while nothing is chosen
        Rectangle {
            visible: win.stage === 0 && win.pointer.x >= 0
            x: 0
            y: win.pointer.y
            width: win.width
            height: 1
            color: Qt.alpha(Theme.primary, 0.35)
        }
        Rectangle {
            visible: win.stage === 0 && win.pointer.x >= 0
            x: win.pointer.x
            y: 0
            width: 1
            height: win.height
            color: Qt.alpha(Theme.primary, 0.35)
        }

        // The size in real pixels, by the pointer while choosing
        Rectangle {
            visible: win.stage === 0 && win.lit.width > 0 && win.pointer.x >= 0
            x: Math.min(win.pointer.x + 16, win.width - width - 8)
            y: Math.min(win.pointer.y + 18, win.height - height - 8)
            width: sizeText.implicitWidth + 16
            height: 24
            color: "transparent"

            Panel {}

            Text {
                id: sizeText
                anchors.centerIn: parent
                text: Math.round(win.lit.width * Snap.scale) + " × " + Math.round(win.lit.height * Snap.scale)
                color: Theme.text
                font.family: Theme.mono
                font.pixelSize: 12
            }
        }

        // The mark that is picked
        Rectangle {
            readonly property rect b: win.picked >= 0 && win.picked < win.marks.length ? win.bounds(win.marks[win.picked]) : Qt.rect(0, 0, 0, 0)
            visible: win.picked >= 0
            x: b.x - 4
            y: b.y - 4
            width: b.width + 8
            height: b.height + 8
            color: "transparent"
            border.color: Theme.primary
            border.width: 1
            radius: Theme.square ? 0 : 4
        }

        MouseArea {
            id: input
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: win.stage === 0 ? Qt.CrossCursor
                : win.tool === "select" ? Qt.ArrowCursor
                : win.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor
            property point last
            property bool moving: false
            property bool reselect: false

            onExited: if (win.stage === 0 && !pressed) win.pointer = Qt.point(-1, -1)

            onPressed: mouse => {
                if (mouse.button === Qt.RightButton) {
                    if (win.stage === 0) Qt.quit();
                    return;
                }
                win.pointer = Qt.point(mouse.x, mouse.y);
                last = win.pointer;
                if (win.stage === 0) {
                    win.from = win.pointer;
                    return;
                }
                typing.commit();
                if (win.tool === "select") {
                    const i = win.hit(mouse.x, mouse.y);
                    win.picked = i;
                    if (i >= 0) {
                        // One history step for the whole move
                        win.commit(win.marks.slice());
                        moving = true;
                    } else if (!win.inside(win.sel, mouse.x, mouse.y) && !win.fileMode) {
                        // Outside the chosen part: choose anew
                        reselect = true;
                        win.from = win.pointer;
                    }
                    return;
                }
                if (!win.inside(win.sel, mouse.x, mouse.y))
                    return;
                win.picked = -1;
                if (win.tool === "text")
                    typing.start(mouse.x, mouse.y - 14, "");
                else if (win.tool === "number")
                    win.commit(win.marks.concat([{ type: "number", x1: mouse.x, y1: mouse.y, n: win.nextNumber(), color: win.ink.toString() }]));
                else
                    win.draft = { type: win.tool, color: win.ink.toString(), x1: mouse.x, y1: mouse.y, x2: mouse.x, y2: mouse.y, pts: [[mouse.x, mouse.y]], size: settings.lineSize };
            }

            onPositionChanged: mouse => {
                win.pointer = Qt.point(mouse.x, mouse.y);
                if (!pressed)
                    return;
                if (win.stage === 0 || reselect) {
                    if (Snap.mode !== "window" && Math.hypot(mouse.x - win.from.x, mouse.y - win.from.y) > 4)
                        win.dragging = true;
                    if (reselect && win.dragging)
                        win.stage = 0;
                } else if (moving) {
                    const list = win.marks.slice();
                    list[win.picked] = win.moved(list[win.picked], mouse.x - last.x, mouse.y - last.y);
                    win.marks = list;
                    last = win.pointer;
                } else if (win.draft) {
                    const d = Object.assign({}, win.draft);
                    if (d.type === "pen" || d.type === "marker")
                        d.pts = d.pts.concat([[mouse.x, mouse.y]]);
                    d.x2 = mouse.x;
                    d.y2 = mouse.y;
                    win.draft = d;
                }
            }

            onReleased: mouse => {
                if (mouse.button === Qt.RightButton)
                    return;
                if (win.stage === 0) {
                    if (win.dragging)
                        win.choose(win.clip(win.norm(win.from.x, win.from.y, mouse.x, mouse.y)));
                    else if (!reselect)
                        win.choose(win.windowAt(mouse.x, mouse.y));
                    if (win.stage === 0 && reselect)
                        win.stage = 1;
                    win.dragging = false;
                } else if (win.draft) {
                    const d = win.draft;
                    win.draft = null;
                    const big = d.type === "pen" || d.type === "marker" ? d.pts.length > 1 : Math.hypot(d.x2 - d.x1, d.y2 - d.y1) > 4;
                    if (big)
                        win.commit(win.marks.concat([d]));
                }
                moving = false;
                reselect = false;
            }

            onDoubleClicked: mouse => {
                // A text is written again where it stands
                const i = win.hit(mouse.x, mouse.y);
                if (win.stage === 1 && i >= 0 && win.marks[i].type === "text") {
                    const m = win.marks[i];
                    win.commit(win.marks.filter((x, j) => j !== i));
                    win.picked = -1;
                    win.ink = m.color;
                    typing.start(m.x1, m.y1, m.text);
                }
            }

            onWheel: wheel => wheel.accepted = true
        }

        // Writing a text mark
        TextInput {
            id: typing
            visible: false
            color: win.ink
            font.family: "Noto Sans"
            font.pixelSize: 22
            font.weight: Font.DemiBold
            selectionColor: Theme.primary
            cursorVisible: visible

            function start(x0, y0, t) {
                x = x0;
                y = y0;
                text = t;
                visible = true;
                forceActiveFocus();
            }

            function commit() {
                if (!visible)
                    return;
                visible = false;
                if (text.trim() !== "")
                    win.commit(win.marks.concat([{ type: "text", x1: x, y1: y, text: text, w: contentWidth, color: win.ink.toString() }]));
                text = "";
                root.forceActiveFocus();
            }

            Keys.onReturnPressed: commit()
            Keys.onEnterPressed: commit()
            Keys.onEscapePressed: { text = ""; commit(); }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -4
                color: "transparent"
                border.color: Qt.alpha(Theme.primary, 0.6)
                radius: 3
                width: Math.max(parent.contentWidth, 12)
            }
        }

        // Handles on the edges and corners crop the chosen part
        Repeater {
            model: win.stage === 1 && !win.busy ? [[0, 0], [0.5, 0], [1, 0], [1, 0.5], [1, 1], [0.5, 1], [0, 1], [0, 0.5]] : []
            Rectangle {
                id: handle
                required property var modelData
                readonly property real fx: modelData[0]
                readonly property real fy: modelData[1]
                x: win.sel.x + fx * win.sel.width - 5
                y: win.sel.y + fy * win.sel.height - 5
                width: 10
                height: 10
                radius: 0
                color: Theme.surface
                border.color: Theme.primary
                border.width: 2

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    preventStealing: true
                    cursorShape: handle.fx === 0.5 ? Qt.SizeVerCursor : handle.fy === 0.5 ? Qt.SizeHorCursor
                        : (handle.fx === handle.fy) ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                    property rect start
                    onPressed: start = win.sel
                    onPositionChanged: mouse => {
                        const p = mapToItem(root, mouse.x, mouse.y);
                        let x1 = start.x, y1 = start.y, x2 = start.x + start.width, y2 = start.y + start.height;
                        if (handle.fx === 0) x1 = p.x;
                        if (handle.fx === 1) x2 = p.x;
                        if (handle.fy === 0) y1 = p.y;
                        if (handle.fy === 1) y2 = p.y;
                        const r = win.clip(win.norm(x1, y1, x2, y2));
                        if (r.width >= 2 && r.height >= 2)
                            win.sel = r;
                    }
                }
            }
        }

        // The tools, above the chosen part where there is room
        Rectangle {
            id: bar
            visible: win.stage === 1 && !win.busy
            width: tools.implicitWidth + 16
            height: 50
            color: "transparent"
            x: Math.max(8, Math.min(win.sel.x + win.sel.width / 2 - width / 2, win.width - width - 8))
            y: win.sel.y - height - 14 >= 8 ? win.sel.y - height - 14
                : win.sel.y + win.sel.height + 14 + height + 40 <= win.height ? win.sel.y + win.sel.height + 14
                : win.sel.y + 14

            Panel {}

            // Clicks here are not drawing
            MouseArea { anchors.fill: parent }

            Row {
                id: tools
                anchors.centerIn: parent
                spacing: 2

                // The name and the size, as a panel's header
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    rightPadding: 12
                    leftPadding: 4
                    spacing: 1

                    Text {
                        text: "UTSU"
                        color: Theme.primary
                        font.family: Theme.mono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        font.letterSpacing: 1.5
                    }

                    Text {
                        text: Math.round(win.sel.width * Snap.scale) + "×" + Math.round(win.sel.height * Snap.scale)
                        color: Theme.textDim
                        font.family: Theme.mono
                        font.pixelSize: 11
                    }
                }

                Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: Theme.outlineVariant }

                Repeater {
                    model: [
                        ["select", 0xf01bf, "Select and move · V"],
                        ["arrow", 0xf005c, "Arrow · A"],
                        ["rect", 0xf0e5f, "Rectangle · R"],
                        ["pen", 0xf0f49, "Pen · P"],
                        ["marker", 0xf0652, "Highlighter · H"],
                        ["text", 0xf0284, "Text · T"],
                        ["number", 0xf0ca1, "Numbers · N"],
                        ["redact", 0xf00b5, "Hide · X"]
                    ]
                    ToolButton {
                        required property var modelData
                        glyph: modelData[1]
                        tip: modelData[2]
                        on: win.tool === modelData[0]
                        onClicked: { typing.commit(); win.tool = modelData[0]; }
                    }
                }

                Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: Theme.outlineVariant }

                // The colour: a click shows the others
                Item {
                    width: 34
                    height: 34
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        radius: 0
                        color: win.ink
                        border.color: Theme.outline
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { sizer.visible = false; palette.visible = !palette.visible; }
                    }

                    Rectangle {
                        id: palette
                        visible: false
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + 12
                        width: swatches.implicitWidth + 20
                        height: 42
                        color: "transparent"

                        Panel {}

                        Row {
                            id: swatches
                            anchors.centerIn: parent
                            spacing: 6
                            Repeater {
                                model: win.inks
                                Rectangle {
                                    required property var modelData
                                    required property int index
                                    width: 22
                                    height: 22
                                    radius: 0
                                    color: modelData
                                    border.color: Qt.colorEqual(win.ink, modelData) ? Theme.primary : Theme.outlineVariant
                                    border.width: Qt.colorEqual(win.ink, modelData) ? 2 : 1
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { win.setInk(modelData); palette.visible = false; }
                                    }
                                }
                            }
                        }
                    }
                }

                // The line width: a click shows the slider
                Item {
                    width: 34
                    height: 34
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.round(3 + 4 * settings.lineSize)
                        height: width
                        radius: width / 2
                        color: Theme.text
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { palette.visible = false; sizer.visible = !sizer.visible; }
                        onWheel: wheel => win.setSize(settings.lineSize + (wheel.angleDelta.y > 0 ? 0.25 : -0.25))
                    }

                    Rectangle {
                        id: sizer
                        visible: false
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + 12
                        width: 220
                        height: 42
                        color: "transparent"

                        Panel {}

                        Item {
                            id: track
                            x: 14
                            width: 150
                            height: parent.height

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 2
                                color: Theme.outlineVariant
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                x: (settings.lineSize - win.minSize) / (win.maxSize - win.minSize) * track.width - width / 2
                                width: 12
                                height: 12
                                color: Theme.primary
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                cursorShape: Qt.PointingHandCursor
                                function at(mx) {
                                    return win.minSize + Math.max(0, Math.min(1, (mx - 6) / track.width)) * (win.maxSize - win.minSize);
                                }
                                onPressed: mouse => {
                                    if (win.sizable()) { win.past = win.past.concat([win.marks]); win.future = []; }
                                    win.setSize(at(mouse.x), true);
                                }
                                onPositionChanged: mouse => { if (pressed) win.setSize(at(mouse.x), true); }
                                onWheel: wheel => win.setSize(settings.lineSize + (wheel.angleDelta.y > 0 ? 0.25 : -0.25))
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            text: settings.lineSize.toFixed(2) + "×"
                            color: Theme.textDim
                            font.family: Theme.mono
                            font.pixelSize: 11
                        }
                    }
                }

                ToolButton { glyph: 0xf113d; tip: "Read the text · O"; dim: !Snap.ocrReady; on: win.ocrState !== ""; onClicked: win.ocrState !== "" ? win.ocrState = "" : win.readText() }

                Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: Theme.outlineVariant }

                ToolButton { glyph: 0xf054c; tip: "Undo · Ctrl+Z"; dim: win.past.length === 0; onClicked: win.undo() }
                ToolButton { glyph: 0xf044e; tip: "Redo · Ctrl+Shift+Z"; dim: win.future.length === 0; onClicked: win.redo() }

                Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: Theme.outlineVariant }

                ToolButton { glyph: 0xf018f; tip: "Copy · Ctrl+C"; onClicked: win.finish(true, false) }
                ToolButton { glyph: 0xf0193; tip: "Save · Ctrl+S"; onClicked: win.finish(false, true) }
                ToolButton { glyph: 0xf012c; tip: "Copy and save · Enter"; strong: true; onClicked: win.finish(true, true) }
                ToolButton { glyph: 0xf0156; tip: "Close · Esc"; onClicked: Qt.quit() }
            }
        }

        // The text that was read, beside the chosen part
        Rectangle {
            id: ocrPanel
            visible: win.ocrState !== "" && !win.busy
            readonly property bool onRight: win.sel.x + win.sel.width + 16 + width <= win.width
            width: 340
            height: Math.min(420, ocrCol.implicitHeight + 24)
            x: onRight ? win.sel.x + win.sel.width + 16 : Math.max(8, win.sel.x - width - 16)
            y: Math.max(8, Math.min(win.sel.y, win.height - height - 8))
            color: "transparent"
            clip: true

            Panel {}

            MouseArea { anchors.fill: parent }

            Column {
                id: ocrCol
                x: 14
                y: 12
                width: parent.width - 28
                spacing: 8

                // A panel's header: icon, title and a word on how it went
                Row {
                    spacing: 12

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: String.fromCodePoint(0xf113d)
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: 22
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: "Text"
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: 15
                            font.weight: Font.Bold
                        }

                        Text {
                            text: win.ocrState === "busy" ? "READING" : win.ocrState === "error" ? "NOT READ" : "COPIED"
                            color: Theme.primary
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.letterSpacing: 1.5
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant }

                TextEdit {
                    visible: win.ocrState !== "busy"
                    width: parent.width
                    text: win.ocrText
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    color: Theme.text
                    selectionColor: Theme.primary
                    font.family: Theme.mono
                    font.pixelSize: 13
                }
            }
        }


        // The last screenshots on the right: a tilted stack that fans out under the pointer
        Item {
            id: recents
            visible: win.stage === 0 && win.shelf && Snap.recents.length > 0 && !win.dragging && Snap.mode !== "text"
            readonly property bool open: shelfHover.hovered
            width: 190
            height: open ? 24 + Snap.recents.length * 118 : 154
            anchors.right: parent.right
            anchors.rightMargin: 22
            anchors.verticalCenter: parent.verticalCenter
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            HoverHandler { id: shelfHover }

            Text {
                x: 5
                y: 0
                text: "RECENT"
                color: Theme.primary
                font.family: Theme.mono
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 1.5
            }

            Repeater {
                model: Snap.recents
                Rectangle {
                    id: card
                    required property string modelData
                    required property int index
                    readonly property int count: Snap.recents.length
                    width: 180
                    height: 104
                    x: 5
                    // Stacked newest on top; fanned out in a column on hover
                    y: 24 + (recents.open ? index * 118 : (count - 1 - index) * 6)
                    z: count - index
                    rotation: recents.open ? 0 : (index % 2 === 0 ? -3 : 3) * (index === 0 ? 0.5 : 1)
                    radius: 0
                    color: Theme.surfaceContainer
                    border.color: cardMouse.containsMouse ? Theme.primary : Theme.outlineVariant
                    border.width: cardMouse.containsMouse ? 2 : 1
                    Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on rotation { NumberAnimation { duration: 180 } }

                    Image {
                        anchors.fill: parent
                        anchors.margins: 4
                        source: card.modelData
                        sourceSize: Qt.size(360, 208)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { Snap.edit(card.modelData); Qt.quit(); }
                    }
                }
            }
        }

        // Every shortcut, in the bottom left corner, as a panel
        Item {
            id: guide
            visible: settings.guide && !win.busy && !win.dragging
            readonly property var rows: win.stage === 1 ? [
                ["V", "select and move"], ["A", "arrow"], ["R", "rectangle"], ["P", "pen"],
                ["H", "highlighter"], ["T", "text"], ["N", "numbers"], ["X", "hide"],
                ["1–7", "colour"], ["− +", "line width"], ["O", "read the text"], ["DEL", "remove the picked mark"],
                ["2×CLICK", "write a text again"], ["CTRL Z", "undo"], ["CTRL ⇧ Z", "redo"],
                ["ENTER", "copy and save"], ["CTRL C", "copy"], ["CTRL S", "save"], ["ESC", "close"]
            ] : Snap.mode === "text" ? [
                ["DRAG", "over the text"], ["CLICK", "a window"], ["", "read and copied as text"], ["ESC", "close"]
            ] : [
                ["DRAG", "an area"], ["CLICK", "a window"], ["CLICK", "beside them: the screen"],
                ["ENTER", "what is lit"], ["SPACE", "recent on and off"], ["CLICK", "a recent one to edit"],
                ["ESC", "close"]
            ]
            x: 22
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 28
            width: 300
            height: guideCol.implicitHeight + 28

            Panel {}

            Column {
                id: guideCol
                x: 16
                y: 14
                width: parent.width - 32
                spacing: 4

                Item {
                    width: parent.width
                    height: 22

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Shortcuts"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: 14
                        font.weight: Font.Bold
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "? HIDES"
                        color: Theme.textDim
                        font.family: Theme.mono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 1.2
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant }

                Item { width: 1; height: 2 }

                Repeater {
                    model: guide.rows
                    Row {
                        required property var modelData
                        spacing: 10

                        Text {
                            width: 74
                            text: parent.modelData[0]
                            color: Theme.primary
                            font.family: Theme.mono
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            font.letterSpacing: 1.2
                        }

                        Text {
                            text: parent.modelData[1]
                            color: Theme.textDim
                            font.family: Theme.mono
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }

        // With the guide hidden: how to bring it back
        Item {
            visible: !settings.guide && !win.busy && !win.dragging
            x: 22
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 28
            width: back.implicitWidth + 28
            height: 30

            Panel {}

            Row {
                id: back
                anchors.centerIn: parent
                spacing: 7

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "?"
                    color: Theme.primary
                    font.family: Theme.mono
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "shortcuts"
                    color: Theme.textDim
                    font.family: Theme.mono
                    font.pixelSize: 12
                }
            }
        }
    }
}
