import Quickshell
import Quickshell.Io
import QtQuick

// Weather from Open-Meteo (open-meteo.com, free, no key) for a place you pick: the icon
// and temperature by the clock, and this panel under it. The place is kept in
// ~/.local/state/yunagi/weather-place.
Scope {
    id: root

    property bool open: false
    property var screen: null
    signal closeRequested()

    readonly property var places: [
        { id: "trollhattan", name: "Trollhättan", lat: 58.2837, lon: 12.2886 },
        { id: "goteborg", name: "Göteborg", lat: 57.7089, lon: 11.9746 },
        { id: "ulricehamn", name: "Ulricehamn", lat: 57.7916, lon: 13.4142 }
    ]
    property var place: places[0]
    property var data: null
    readonly property bool ready: data !== null && data.current !== undefined
    readonly property real temp: ready ? data.current.temperature_2m : 0

    function pick(id) {
        placeFile.setText(id);
        selectPlace(id);
    }

    // Wait for the saved location before requesting the first forecast.
    function selectPlace(id) {
        const next = places.find(p => p.id === id) || places[0];
        if (fetchProc.placeId && next.id === place.id) return;
        data = null;
        place = next;
        fetch();
    }
    function fetch() {
        if (fetchProc.running) return;
        const p = place;
        fetchProc.placeId = p.id;
        fetchProc.command = ["curl", "-fsS", "--max-time", "15",
            "https://api.open-meteo.com/v1/forecast?latitude=" + p.lat + "&longitude=" + p.lon
            + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day"
            + "&hourly=temperature_2m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min"
            + "&timezone=Europe%2FStockholm&forecast_days=5&wind_speed_unit=ms"];
        fetchProc.running = true;
    }

    // WMO weather codes: icon (day/night) and a line for the panel
    function icon(code, day) {
        if (code === 0 || code === 1) return day ? "󰖙" : "󰖔";
        if (code === 2) return day ? "󰖕" : "󰼱";
        if (code === 3) return "󰖐";
        if (code === 45 || code === 48) return "󰖑";
        if (code >= 51 && code <= 57) return "󰖗";
        if (code === 61 || code === 80 || code === 63 || code === 81 || code === 66) return "󰖗";
        if (code === 65 || code === 82 || code === 67) return "󰖖";
        if (code === 71 || code === 73 || code === 77 || code === 85) return "󰖘";
        if (code === 75 || code === 86) return "󰼶";
        if (code >= 95) return "󰖓";
        return "󰖐";
    }
    function mood(code, day) {
        if (code === 0) return day ? "CLEAR SKIES" : "STARRY NIGHT";
        if (code === 1) return "MOSTLY CLEAR";
        if (code === 2) return "SOME CLOUDS";
        if (code === 3) return "GREY SKIES";
        if (code === 45 || code === 48) return "FOGGY";
        if (code >= 51 && code <= 57) return "DRIZZLE";
        if (code === 65 || code === 82 || code === 67) return "POURING";
        if ((code >= 61 && code <= 66) || code === 80 || code === 81) return "RAINY";
        if (code >= 71 && code <= 77) return "SNOWING";
        if (code === 85 || code === 86) return "SNOW SHOWERS";
        if (code >= 95) return "THUNDER";
        return "";
    }
    function deg(t) {
        return Math.round(t) + "°";
    }

    Process {
        id: fetchProc
        property string placeId: ""
        stdout: StdioCollector { id: forecast }
        onExited: code => {
            // If the location changed during the request, fetch only the latest choice.
            if (placeId !== root.place.id) {
                Qt.callLater(root.fetch);
                return;
            }
            if (code !== 0) return;
            try {
                const result = JSON.parse(forecast.text);
                if (result.current && result.hourly && result.daily) root.data = result;
            } catch (e) {}
        }
    }
    FileView {
        id: placeFile
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/yunagi/weather-place"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.selectPlace(text().trim())
        onLoadFailed: root.selectPlace("")
    }
    Timer {
        interval: 15 * 60000
        running: true
        repeat: true
        onTriggered: root.fetch()
    }

    // The next hours from now, every other hour
    readonly property var hours: {
        if (!ready) return [];
        const h = data.hourly, now = data.current.time.slice(0, 13);
        let i = h.time.findIndex(t => t.slice(0, 13) >= now);
        const out = [];
        for (i = Math.max(0, i) + 1; out.length < 6 && i < h.time.length; i += 2)
            out.push({ time: h.time[i].slice(11, 16), code: h.weather_code[i], day: h.is_day[i], t: h.temperature_2m[i] });
        return out;
    }
    readonly property var days: {
        if (!ready) return [];
        const d = data.daily;
        return d.time.map((t, i) => ({
            name: i === 0 ? "Today" : new Date(t + "T12:00").toLocaleDateString(Qt.locale("en_GB"), "dddd"),
            code: d.weather_code[i], lo: d.temperature_2m_min[i], hi: d.temperature_2m_max[i]
        }));
    }

    BarPanel {
        visible: root.open
        screen: root.screen
        onCloseRequested: root.closeRequested()
        placement: BarPanel.TopCenter
        implicitWidth: 400
        implicitHeight: col.implicitHeight + 32

        Column {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 12

            PanelHeader {
                icon: root.ready ? root.icon(root.data.current.weather_code, root.data.current.is_day) : "󰖐"
                title: root.place.name
                mood: root.ready ? root.mood(root.data.current.weather_code, root.data.current.is_day)
                    : fetchProc.running ? "LOOKING UP…" : "UNAVAILABLE"
                hasSwitch: false

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.ready ? root.deg(root.temp) : "—"
                    color: Colors.text
                    font.family: Colors.mono
                    font.pixelSize: 34
                    font.weight: Font.Bold
                }
            }

            // Feels like, wind and humidity
            Row {
                visible: root.ready
                width: parent.width

                Repeater {
                    model: root.ready ? [
                        { icon: "󰔏", label: "FEELS LIKE", value: root.deg(root.data.current.apparent_temperature) },
                        { icon: "󰖝", label: "WIND", value: Math.round(root.data.current.wind_speed_10m) + " m/s" },
                        { icon: "󰖎", label: "HUMIDITY", value: root.data.current.relative_humidity_2m + " %" }
                    ] : []

                    Column {
                        required property var modelData
                        width: col.width / 3
                        spacing: 2
                        Text {
                            text: parent.modelData.label
                            color: Colors.textDim
                            font.family: Colors.mono
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            font.letterSpacing: 1
                        }
                        Text {
                            text: parent.modelData.icon + " " + parent.modelData.value
                            color: Colors.text
                            font.family: Colors.mono
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            Divider {}

            SectionHead { label: "NEXT HOURS"; value: "" }

            Row {
                width: parent.width

                Repeater {
                    model: root.hours

                    Column {
                        required property var modelData
                        width: col.width / 6
                        spacing: 4
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: parent.modelData.time
                            color: Colors.textDim
                            font.family: Colors.mono
                            font.pixelSize: 11
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.icon(parent.modelData.code, parent.modelData.day)
                            color: Colors.primary
                            font.family: Colors.mono
                            font.pixelSize: 18
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.deg(parent.modelData.t)
                            color: Colors.text
                            font.family: Colors.mono
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                    }
                }
            }

            Divider {}

            SectionHead { label: "5 DAYS"; value: "" }

            Repeater {
                model: root.days

                Item {
                    required property var modelData
                    width: col.width
                    height: 22

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.name
                        color: Colors.text
                        font.family: Colors.mono
                        font.pixelSize: 13
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.icon(modelData.code, 1)
                        color: Colors.primary
                        font.family: Colors.mono
                        font.pixelSize: 16
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.deg(modelData.lo) + "  /  " + root.deg(modelData.hi)
                        color: Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 13
                    }
                }
            }

            Divider {}

            // The place
            Row {
                width: parent.width
                spacing: 6

                Repeater {
                    model: root.places

                    Rectangle {
                        required property var modelData
                        readonly property bool on: root.place.id === modelData.id
                        width: (col.width - 12) / 3
                        height: 32
                        radius: 0
                        color: on ? Colors.surfaceContainerHighest : (placeMouse.containsMouse ? Colors.surfaceContainerHigh : "transparent")
                        border.color: on ? Colors.primary : Colors.outlineVariant
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: modelData.name
                            color: parent.on ? Colors.text : Colors.textDim
                            font.family: Colors.mono
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            id: placeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.pick(modelData.id)
                        }
                    }
                }
            }

            Text {
                text: "Open-Meteo · every 15 minutes"
                color: Colors.textDim
                font.family: Colors.mono
                font.pixelSize: 10
            }
        }
    }
}
