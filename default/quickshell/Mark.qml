import Quickshell
import Quickshell.Io
import QtQuick

// A Yunagi mark (mark/NAME.svg). Colour themes recolour its gradient (Colors.markStops);
// the yunagi theme keeps the original green, cyan and magenta.
Image {
    id: mark
    property string name: "diamant"
    readonly property string url: Qt.resolvedUrl("mark/" + name + ".svg")
    readonly property var stops: Colors.markStops
    source: stops && svg.loaded
        ? "data:image/svg+xml;utf8," + encodeURIComponent(svg.text()
            .replace("#4ade80", stops[0]).replace("#22d3ee", stops[1]).replace("#e879f9", stops[2]))
        : url

    FileView {
        id: svg
        path: mark.url.replace("file://", "")
        blockLoading: true
    }
}
