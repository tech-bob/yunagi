pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// What the launcher and the dock share: starting an app, and the apps kept in the dock
Singleton {
    id: root

    readonly property string state: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/yunagi"
    // Appearance → Dock (yunagi-settings writes the file)
    readonly property bool dock: dockFile.text().trim() === "on"
    // Desktop ids in dock order
    readonly property var pinned: {
        try { return JSON.parse(pinnedFile.text()); } catch (e) { return ["org.gnome.Nautilus", "firefox", "kitty"]; }
    }

    // Started from the launcher and no window yet (Starting.qml)
    property var starting: null
    property var startingScreen: null

    function togglePin(id) {
        pinnedFile.setText(JSON.stringify(pinned.includes(id) ? pinned.filter(p => p !== id) : pinned.concat([id])) + "\n");
    }

    function launch(app) {
        if (app.runInTerminal)
            Quickshell.execDetached(["kitty", "-e"].concat(app.command));
        else
            app.execute();
    }

    FileView {
        id: dockFile
        path: root.state + "/dock"
        // Missing until the dock is turned on
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }

    FileView {
        id: pinnedFile
        path: root.state + "/dock-apps.json"
        // Missing until an app is added or removed
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
}
