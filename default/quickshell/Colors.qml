pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Colours from matugen, written to ~/.local/state/yunagi/colors.json from the template in
// ~/.config/matugen/templates; until then Yunagi's dark defaults
Singleton {
    readonly property var c: {
        try { return JSON.parse(file.text()); } catch (e) { return {}; }
    }
    // Bar geometry: the bar sits flush at the top; panels open panelTop px down
    readonly property int barHeight: 30
    readonly property int panelTop: barHeight + 8

    readonly property color primary: c.primary || "#52d5ff"
    readonly property color surface: c.surface || "#04090a"
    readonly property color surfaceContainer: c.surfaceContainer || "#0f1619"
    readonly property color surfaceContainerHigh: c.surfaceContainerHigh || "#192124"
    readonly property color surfaceContainerHighest: c.surfaceContainerHighest || "#222b2f"
    readonly property color secondaryContainer: c.secondaryContainer || "#2c4a60"
    readonly property color text: c.text || "#d9e4ea"
    readonly property color textDim: c.textDim || "#bdc8ce"
    readonly property color outline: c.outline || "#879298"
    readonly property color tertiary: c.tertiary || "#abc8f7"
    readonly property color outlineVariant: c.outlineVariant || "#3d484d"
    // Gradient of the Yunagi mark in a colour theme; null keeps the original (Mark.qml)
    readonly property var markStops: c.mark || null

    // Appearance → Panels & menus: how much of the desktop shows through (yunagi-settings)
    readonly property string panelLevel: panelFile.text().trim() || "light"
    readonly property real panelAlpha: ({ off: 1, light: 0.94, medium: 0.85, strong: 0.75 })[panelLevel] ?? 0.94
    // Appearance → Bar, on its own so the two can be mixed
    readonly property string barLevel: barFile.text().trim() || "light"
    readonly property real barAlpha: ({ off: 1, light: 0.65, medium: 0.5, strong: 0.35 })[barLevel] ?? 0.65
    // Menus and prompts a little more solid than panels
    readonly property real menuAlpha: Math.min(1, panelAlpha + 0.04)

    FileView {
        id: barFile
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/yunagi/bar-transparency"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }

    FileView {
        id: panelFile
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/yunagi/panel-transparency"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }

    // Monospace font chosen in Settings → Font (yunagi-settings writes the file)
    readonly property string mono: fontFile.text().trim() || "Hack Nerd Font"

    // Style from yunagi-theme: rounded (Yunagi) or square (corners off, 2 px frames in the accent)
    readonly property bool square: styleFile.text().trim() === "square"
    function r(n) { return square ? 0 : n; }
    readonly property int frameWidth: square ? 2 : 1
    readonly property color frame: square ? primary : outlineVariant

    FileView {
        id: styleFile
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/yunagi/style"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }

    FileView {
        id: fontFile
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/yunagi/font"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }

    FileView {
        id: file
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/yunagi/colors.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
}
