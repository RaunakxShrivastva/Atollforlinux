pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Lightweight Weather Service for Atoll Dock.
// Fetches live temperature and conditions periodically and maps to ii 3D weather icons.
Singleton {
    id: root

    property string temperature: "--°"
    property string condition: "Loading..."
    property string iconGlyph: "wb_sunny"
    property bool loaded: false

    readonly property string iconPath: {
        var c = root.condition.toLowerCase();
        if (c.indexOf("rain") !== -1 || c.indexOf("drizzle") !== -1)
            return "file://" + Quickshell.shellPath("assets/ii/icons/weather/sun-clouds-rain.png");
        if (c.indexOf("thunder") !== -1 || c.indexOf("storm") !== -1)
            return "file://" + Quickshell.shellPath("assets/ii/icons/weather/lightning.png");
        if (c.indexOf("snow") !== -1 || c.indexOf("ice") !== -1)
            return "file://" + Quickshell.shellPath("assets/ii/icons/weather/clouds-snow.png");
        if (c.indexOf("cloud") !== -1 || c.indexOf("overcast") !== -1)
            return "file://" + Quickshell.shellPath("assets/ii/icons/weather/clouds.png");
        return "file://" + Quickshell.shellPath("assets/ii/icons/weather/sun.png");
    }

    function parseWeather(output) {
        var str = String(output).trim();
        if (!str || str.indexOf("°") === -1) return;

        var parts = str.split(" ");
        root.temperature = parts[0].replace("+", "");
        root.condition = parts.slice(1).join(" ") || "Clear";
        root.loaded = true;

        var condLower = root.condition.toLowerCase();
        if (condLower.indexOf("rain") !== -1 || condLower.indexOf("drizzle") !== -1) {
            root.iconGlyph = "rainy";
        } else if (condLower.indexOf("cloud") !== -1 || condLower.indexOf("overcast") !== -1) {
            root.iconGlyph = "cloud";
        } else if (condLower.indexOf("thunder") !== -1 || condLower.indexOf("storm") !== -1) {
            root.iconGlyph = "thunderstorm";
        } else if (condLower.indexOf("snow") !== -1 || condLower.indexOf("ice") !== -1) {
            root.iconGlyph = "ac_unit";
        } else if (condLower.indexOf("fog") !== -1 || condLower.indexOf("mist") !== -1) {
            root.iconGlyph = "foggy";
        } else {
            root.iconGlyph = "wb_sunny";
        }
    }

    Process {
        id: weatherProc
        command: ["curl", "-s", "--max-time", "4", "https://wttr.in/?format=%t+%C"]
        stdout: SplitParser {
            onRead: data => {
                root.parseWeather(data);
            }
        }
    }

    Timer {
        id: pollTimer
        interval: 15 * 60 * 1000 // 15 mins
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    function refresh() {
        if (!weatherProc.running) {
            weatherProc.running = true;
        }
    }

    Component.onCompleted: {
        root.refresh();
    }
}
