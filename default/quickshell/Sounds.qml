pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

// The sound for each kind, as chosen in Settings → Sounds (yunagi-settings writes
// sounds.json): Yunagi's own (sounds/ in the repo), freedesktop's, or none
Singleton {
    id: root
    readonly property var chosen: {
        try { return JSON.parse(file.text()); } catch (e) { return {}; }
    }
    readonly property var defaults: ({ notify: "freedesktop", critical: "yunagi", eyes: "yunagi", rest: "yunagi", top: "freedesktop", plug: "freedesktop" })
    readonly property string own: Quickshell.env("HOME") + "/.local/share/yunagi/sounds/"
    readonly property string fd: "/usr/share/sounds/freedesktop/stereo/"
    readonly property var files: ({
        notify: { yunagi: own + "critical.oga", low: own + "notify-low.oga", wood: own + "notify-wood.oga",
                  piano: own + "notify-piano.oga", freedesktop: fd + "dialog-warning.oga" },
        critical: { yunagi: own + "critical.oga", low: own + "notify-low.oga", wood: own + "notify-wood.oga",
                    piano: own + "notify-piano.oga", freedesktop: fd + "complete.oga" },
        eyes: { yunagi: own + "eyes.oga", freedesktop: fd + "dialog-information.oga" },
        rest: { yunagi: own + "rest.oga", freedesktop: fd + "bell.oga" },
        top: { yunagi: own + "top.oga", freedesktop: fd + "audio-volume-change.oga" },
        plug: { yunagi: own + "plug.oga", freedesktop: fd + "power-plug.oga" },
        // Played by Utsu and yunagi-screenshot; here only to hear it in Settings
        screenshot: { yunagi: own + "screenshot.oga", freedesktop: fd + "camera-shutter.oga" }
    })

    function play(kind) {
        const f = files[kind][chosen[kind] || defaults[kind]];
        if (f)
            Quickshell.execDetached(["pw-play", f]);
    }

    // Settings → Sounds plays a choice once when it is picked
    function preview(kind, choice) {
        const f = (files[kind] || {})[choice];
        if (f)
            Quickshell.execDetached(["pw-play", f]);
    }

    // The charger plugged in (UPower leaves battery power)
    Connections {
        target: UPower
        function onOnBatteryChanged() {
            if (!UPower.onBattery)
                root.play("plug");
        }
    }

    FileView {
        id: file
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/yunagi/sounds.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
}
