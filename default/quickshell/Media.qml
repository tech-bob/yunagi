import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick

// Media keys: they control the player that plays; when none does, the one that played last.
Scope {
    id: root

    // Players that have played, the one that started or stopped last first
    property var recent: []

    function touch(player) {
        recent = [player].concat(recent.filter(p => p !== player));
    }

    function current() {
        const players = Mpris.players.values;
        const known = recent.filter(p => players.includes(p)).concat(players.filter(p => !recent.includes(p)));
        return known.find(p => p.isPlaying) ?? known[0] ?? null;
    }

    Instantiator {
        model: Mpris.players
        delegate: QtObject {
            id: entry
            required property MprisPlayer modelData
            readonly property bool playing: modelData.isPlaying
            onPlayingChanged: root.touch(modelData)
            Component.onDestruction: root.recent = root.recent.filter(p => p !== entry.modelData)
        }
    }

    IpcHandler {
        target: "media"

        function toggle(): void {
            const p = root.current();
            if (p?.canTogglePlaying)
                p.togglePlaying();
        }

        function next(): void {
            const p = root.current();
            if (p?.canGoNext)
                p.next();
        }

        function previous(): void {
            const p = root.current();
            if (p?.canGoPrevious)
                p.previous();
        }
    }
}
