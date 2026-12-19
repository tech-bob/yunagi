import Quickshell
import Quickshell.Wayland
import QtQuick

// Panels opened from the bar sit under their icons. The menu can open them centered.
PanelWindow {
    id: panel

    enum Placement { TopRight, TopCenter, Center }
    property int placement: BarPanel.TopRight
    property alias backgroundRadius: background.radius
    property Item keyTarget: null
    signal closeRequested()

    implicitWidth: 380
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    focusable: true
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.layer: WlrLayer.Overlay

    anchors.top: true
    anchors.right: placement === BarPanel.TopRight
    margins.right: placement === BarPanel.TopCenter ? 0 : 10
    margins.top: placement === BarPanel.Center
        ? Math.max(Colors.panelTop, ((screen ? screen.height : 1080) - implicitHeight) / 2)
        : Colors.panelTop

    PanelBackground { id: background }

    Item {
        focus: panel.visible
        Keys.forwardTo: panel.keyTarget ? [panel.keyTarget] : []
        Keys.onEscapePressed: panel.closeRequested()
    }
}
