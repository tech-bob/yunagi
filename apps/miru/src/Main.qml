import QtQuick
import QtQuick.Window

Window {
    id: win
    required property string start
    width: 1100
    height: 760
    minimumWidth: 200
    minimumHeight: 150
    color: Theme.surface
    title: folder.count > 0 ? folder.name + " — Miru" : "Miru"

    Folder {
        id: folder
        // The window opens about the picture's size, at most most of the screen
        Component.onCompleted: {
            open(win.start);
            const size = imageSize();
            if (size.width > 0 && size.height > 0) {
                const f = Math.min(1, Screen.desktopAvailableWidth * 0.85 / size.width,
                                   Screen.desktopAvailableHeight * 0.85 / size.height);
                win.width = Math.max(480, Math.round(size.width * f));
                win.height = Math.max(320, Math.round(size.height * f));
            }
            win.visible = true;
        }
    }

    // Fitted: as large as fits in the window, never past 1:1. Otherwise zoom times its size.
    property bool fitted: true
    property real zoom: 1
    property real panX: 0
    property real panY: 0
    property bool info: false

    readonly property bool animated: /\.(gif|webp)$/i.test(folder.name)
    readonly property Image pic: animated ? anim : still
    readonly property real imgW: pic.implicitWidth
    readonly property real imgH: pic.implicitHeight
    readonly property real fitScale: imgW > 0 && imgH > 0
        ? Math.min(1, view.width / imgW, view.height / imgH) : 1
    readonly property real s: fitted ? fitScale : zoom

    function clampX(v) {
        const m = Math.max(0, (imgW * s - view.width) / 2);
        return Math.max(-m, Math.min(m, v));
    }
    function clampY(v) {
        const m = Math.max(0, (imgH * s - view.height) / 2);
        return Math.max(-m, Math.min(m, v));
    }

    // The point under (px, py) stays where it is
    function zoomAt(f, px, py) {
        if (imgW <= 0)
            return;
        const old = s;
        const nz = Math.max(0.02, Math.min(40, old * f));
        const ix = (px - pic.x) / old, iy = (py - pic.y) / old;
        zoom = nz;
        fitted = false;
        panX = clampX(px - ix * nz - (view.width - imgW * nz) / 2);
        panY = clampY(py - iy * nz - (view.height - imgH * nz) / 2);
    }
    function fit() {
        fitted = true;
        panX = 0;
        panY = 0;
    }
    function actual(px, py) {
        zoomAt(1 / s, px, py);
    }
    function pan(dx, dy) {
        panX = clampX(panX + dx);
        panY = clampY(panY + dy);
    }
    function toggleFullScreen() {
        if (visibility === Window.FullScreen)
            showNormal();
        else
            showFullScreen();
    }

    Item {
        id: view
        anchors.fill: parent
        clip: true
        focus: true

        Image {
            id: still
            visible: !win.animated
            source: win.animated ? "" : folder.url
            onSourceChanged: win.fit()
            autoTransform: true
            asynchronous: true
            mipmap: true
            width: win.imgW * win.s
            height: win.imgH * win.s
            x: (view.width - width) / 2 + win.clampX(win.panX)
            y: (view.height - height) / 2 + win.clampY(win.panY)
        }

        AnimatedImage {
            id: anim
            visible: win.animated
            source: win.animated ? folder.url : ""
            onSourceChanged: win.fit()
            autoTransform: true
            mipmap: true
            width: win.imgW * win.s
            height: win.imgH * win.s
            x: (view.width - width) / 2 + win.clampX(win.panX)
            y: (view.height - height) / 2 + win.clampY(win.panY)
        }

        // The neighbours load into the cache ahead, so stepping is instant
        Repeater {
            model: [folder.nextUrl, folder.prevUrl]
            Image {
                required property url modelData
                visible: false
                source: /\.(gif|webp)$/i.test(modelData) ? "" : modelData
                autoTransform: true
                asynchronous: true
            }
        }

        Text {
            anchors.centerIn: parent
            visible: folder.count === 0 || win.pic.status === Image.Error
            text: folder.count === 0 ? "No pictures here" : "Can't open " + folder.name
            color: Theme.textDim
            font.family: Theme.mono
            font.pixelSize: 14
        }

        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => win.zoomAt(Math.pow(1.0015, event.angleDelta.y), event.x, event.y)
        }

        DragHandler {
            id: drag
            target: null
            property real sx
            property real sy
            onActiveChanged: if (active) {
                sx = win.clampX(win.panX);
                sy = win.clampY(win.panY);
            }
            onTranslationChanged: if (active) {
                win.panX = win.clampX(sx + translation.x);
                win.panY = win.clampY(sy + translation.y);
            }
        }

        TapHandler {
            onDoubleTapped: eventPoint => {
                if (win.fitted && win.fitScale < 1)
                    win.actual(eventPoint.position.x, eventPoint.position.y);
                else
                    win.fit();
            }
        }

        TapHandler {
            acceptedButtons: Qt.BackButton | Qt.ForwardButton
            onTapped: (eventPoint, button) => folder.step(button === Qt.BackButton ? -1 : 1)
        }

        Keys.onPressed: event => {
            const step = Math.max(view.width, view.height) * 0.1;
            switch (event.key) {
            case Qt.Key_Right: case Qt.Key_Space: case Qt.Key_PageDown: case Qt.Key_L:
                folder.step(1); break;
            case Qt.Key_Left: case Qt.Key_Backspace: case Qt.Key_PageUp: case Qt.Key_H:
                folder.step(-1); break;
            case Qt.Key_Home: folder.index = 0; break;
            case Qt.Key_End: folder.index = folder.count - 1; break;
            case Qt.Key_Up: case Qt.Key_K: win.pan(0, step); break;
            case Qt.Key_Down: case Qt.Key_J: win.pan(0, -step); break;
            case Qt.Key_Plus: case Qt.Key_Equal:
                win.zoomAt(1.25, view.width / 2, view.height / 2); break;
            case Qt.Key_Minus:
                win.zoomAt(0.8, view.width / 2, view.height / 2); break;
            case Qt.Key_0: case Qt.Key_R: win.fit(); break;
            case Qt.Key_1: case Qt.Key_A: win.actual(view.width / 2, view.height / 2); break;
            case Qt.Key_F: case Qt.Key_F11: win.toggleFullScreen(); break;
            case Qt.Key_I: win.info = !win.info; break;
            case Qt.Key_Escape:
                if (win.visibility === Window.FullScreen) win.showNormal();
                else Qt.quit();
                break;
            case Qt.Key_Q: Qt.quit(); break;
            default: return;
            }
            event.accepted = true;
        }

        // i: where you are, in Yunagi's panel style
        Rectangle {
            visible: win.info && folder.count > 0
            anchors { left: parent.left; bottom: parent.bottom; margins: 12 }
            width: infoText.implicitWidth + 24
            height: infoText.implicitHeight + 14
            radius: Theme.square ? 0 : 8
            color: Qt.alpha(Theme.surfaceContainer, Theme.panelAlpha)
            border.color: Theme.outlineVariant

            Text {
                id: infoText
                anchors.centerIn: parent
                text: (folder.index + 1) + " / " + folder.count + "   " + folder.name
                      + (win.imgW > 0 ? "   " + win.imgW + " × " + win.imgH
                                        + "   " + Math.round(win.s * 100) + "%" : "")
                color: Theme.text
                font.family: Theme.mono
                font.pixelSize: 12
            }
        }
    }
}
