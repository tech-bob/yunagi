import Quickshell
import Quickshell.Wayland
import QtQuick

// Right-click menu for system tray items: small and rounded, like a context menu.
Scope {
    id: root

    property bool open: false
    property var screen: null
    property var item: null
    // Horizontal centre of the tray icon, in screen-local x
    property real anchorX: 0
    property var stack: []

    signal closeRequested()

    onOpenChanged: stack = []
    onItemChanged: stack = []

    function clean(text) { return text.replace(/_(?=\S)/, ""); }

    QsMenuOpener {
        id: opener
        menu: root.stack.length > 0 ? root.stack[root.stack.length - 1] : (root.item ? root.item.menu : null)
    }

    PanelWindow {
        id: win
        visible: root.open && root.item !== null
        // As wide as the longest entry, within reason
        implicitWidth: Math.min(300, Math.max(180, col.widest + 12))
        implicitHeight: col.implicitHeight + 12
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        screen: root.screen

        anchors {
            top: true
            right: true
        }
        margins {
            top: Colors.panelTop
            right: root.screen ? Math.max(10, root.screen.width - root.anchorX - width / 2) : 10
        }

        Rectangle {
            anchors.fill: parent
            radius: Colors.r(10)
            color: Qt.alpha(Colors.surfaceContainer, Colors.menuAlpha)
            border.color: Colors.frame
            border.width: Colors.frameWidth
        }

        // Esc closes it, as a click beside it does
        Item {
            focus: true
            Keys.onEscapePressed: root.closeRequested()
        }

        Column {
            id: col
            x: 6
            y: 6
            width: parent.width - 12
            property real widest: 0

            // In a submenu: its name, and a click goes back
            TrayEntry {
                owner: col
                visible: root.stack.length > 0
                label: root.stack.length > 0 ? "󰁍  " + root.clean(root.stack[root.stack.length - 1].text) : ""
                onPicked: root.stack = root.stack.slice(0, -1)
            }

            Repeater {
                model: opener.children

                Item {
                    id: entry
                    required property var modelData
                    width: col.width
                    height: modelData.isSeparator ? 9 : row.height

                    Rectangle {
                        visible: entry.modelData.isSeparator
                        anchors.verticalCenter: parent.verticalCenter
                        x: 8
                        width: parent.width - 16
                        height: 1
                        color: Colors.outlineVariant
                    }

                    TrayEntry {
                        id: row
                        owner: col
                        visible: !entry.modelData.isSeparator
                        enabled: entry.modelData.enabled
                        checked: entry.modelData.buttonType !== QsMenuButtonType.None && entry.modelData.checkState === Qt.Checked
                        check: entry.modelData.buttonType !== QsMenuButtonType.None
                        label: root.clean(entry.modelData.text)
                        more: entry.modelData.hasChildren
                        onPicked: {
                            const e = entry.modelData;
                            if (e.hasChildren) {
                                root.stack = root.stack.concat([e]);
                                return;
                            }
                            e.triggered();
                            root.closeRequested();
                        }
                    }
                }
            }
        }
    }
}
