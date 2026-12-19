import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects

// A centered menu. Release the keyboard immediately and keep the window until the fade ends.
PanelWindow {
    id: menu

    required property bool open
    required property var targetScreen
    required property string menuName
    property real menuScale: 1
    property bool animateHeight: true
    property bool closeOnPress: true
    signal closeRequested()

    readonly property alias card: frame
    default property alias menuItems: frame.data

    visible: targetScreen !== null && (open || frame.opacity > 0)
    screen: targetScreen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: menuName
    anchors { top: true; bottom: true; left: true; right: true }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: menu.closeOnPress ? Qt.AllButtons : Qt.LeftButton
        onPressed: if (menu.closeOnPress) menu.closeRequested()
        onClicked: if (!menu.closeOnPress) menu.closeRequested()
    }

    RectangularShadow {
        anchors.fill: frame
        opacity: frame.opacity
        scale: frame.scale
        offset: Qt.vector2d(0, 12)
        radius: frame.radius
        blur: 48
        color: Qt.rgba(0, 0, 0, 0.45)
    }

    component MenuAnimation: NumberAnimation {
        duration: 300
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
    }

    Rectangle {
        id: frame
        anchors.centerIn: parent
        radius: Colors.r(16)
        border.color: Colors.frame
        border.width: Colors.frameWidth
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Colors.surface, Colors.panelAlpha) }
            GradientStop { position: 0.75; color: Qt.alpha(Colors.surfaceContainer, Colors.panelAlpha) }
            GradientStop { position: 1; color: Qt.alpha(Colors.surfaceContainerHigh, Colors.panelAlpha) }
        }
        opacity: menu.open ? 1 : 0
        scale: (menu.open ? 1 : 0.96) * menu.menuScale
        Behavior on opacity { MenuAnimation { duration: 220 } }
        Behavior on scale { MenuAnimation {} }
        Behavior on height { enabled: menu.animateHeight; MenuAnimation {} }

        // Keep clicks inside the card from reaching the background.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: menu.closeOnPress ? Qt.AllButtons : Qt.LeftButton
        }
    }
}
