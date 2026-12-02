import QtQuick
import Utsu

// The background of Yunagi's panels: a soft fall from the surface, square, with the frame
Rectangle {
    anchors.fill: parent
    radius: 0
    border.color: Theme.square ? Theme.primary : Theme.outlineVariant
    border.width: Theme.square ? 2 : 1
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.alpha(Theme.surface, Theme.panelAlpha) }
        GradientStop { position: 1; color: Qt.alpha(Theme.surfaceContainerHigh, Theme.panelAlpha) }
    }
}
