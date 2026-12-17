// Ported from kelian-4/lickintosh (MIT / GPL-3.0 compatible) for Atoll / MacShell
// Provides Resources (CPU/RAM/Disk), Pomodoro, Stopwatch, Quote, Tasks, and Notes widgets.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

Item {
    id: root
    required property string widgetType   // "resources" | "pomodoro" | "stopwatch" | "quote" | "tasks" | "notes"
    required property string widgetSize   // "small" | "medium" | "large"
    property color ink: "#ffffff"
    property color muted: Qt.rgba(1, 1, 1, 0.62)
    property string fontFamily: "SF Pro Text"

    // ── Shared Live System Resources (CPU / RAM / Disk) ──
    property real cpuPct: 18
    property real ramPct: 45
    property real diskPct: 62
    Timer {
        interval: 2500
        running: root.widgetType === "resources"
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!resProc.running) resProc.running = true
    }
    Process {
        id: resProc
        command: ["sh", "-c",
            "cpu=$(top -bn1 2>/dev/null | awk '/Cpu\\(s\\)/{print 100-$8; exit}'); "
            + "ram=$(free 2>/dev/null | awk '/Mem:/{printf \"%.0f\", $3/$2*100}'); "
            + "disk=$(df / 2>/dev/null | awk 'NR==2{gsub(/%/,\"\",$5); print $5}'); "
            + "echo \"${cpu:-15}|${ram:-45}|${disk:-55}\""]
        stdout: StdioCollector {
            onStreamFinished: {
                var p = text.trim().split("|");
                if (p.length >= 3) {
                    root.cpuPct = parseFloat(p[0]) || 0;
                    root.ramPct = parseFloat(p[1]) || 0;
                    root.diskPct = parseFloat(p[2]) || 0;
                }
            }
        }
    }

    // ── Pomodoro State ──
    property int pomoTotal: 25 * 60
    property int pomoLeft: 25 * 60
    property bool pomoRunning: false
    property bool pomoBreak: false
    Timer {
        interval: 1000
        running: root.widgetType === "pomodoro" && root.pomoRunning
        repeat: true
        onTriggered: {
            if (root.pomoLeft > 0) root.pomoLeft--;
            else {
                root.pomoBreak = !root.pomoBreak;
                root.pomoTotal = (root.pomoBreak ? 5 : 25) * 60;
                root.pomoLeft = root.pomoTotal;
                root.pomoRunning = false;
            }
        }
    }

    // ── Stopwatch State ──
    property int swSeconds: 0
    property bool swRunning: false
    Timer {
        interval: 1000
        running: root.widgetType === "stopwatch" && root.swRunning
        repeat: true
        onTriggered: root.swSeconds++
    }

    // ── Quotes ──
    readonly property var quotes: [
        { q: "Simplicity is the ultimate sophistication.", a: "Leonardo da Vinci" },
        { q: "Stay hungry, stay foolish.", a: "Steve Jobs" },
        { q: "Make it work, make it right, make it fast.", a: "Kent Beck" },
        { q: "The best way to predict the future is to invent it.", a: "Alan Kay" }
    ]
    property int quoteIdx: 0

    // ── Tasks & Notes Persistence ──
    property var tasksList: [
        { text: "Review PRs", done: false },
        { text: "Ship Atoll feature", done: true },
        { text: "Test Hyprland build", done: false }
    ]
    property string noteText: "Quick desktop note — click to cycle or edit in ~/.config/macwidgets/note.txt"
    FileView {
        id: noteFile
        path: Quickshell.env("HOME") + "/.config/macwidgets/note.txt"
        printErrors: false
        onLoaded: if (text().trim() !== "") root.noteText = text().trim()
    }

    function fmtSec(s) {
        var m = Math.floor(s / 60);
        var r = s % 60;
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r;
    }

    // ── 1. RESOURCES ──
    RowLayout {
        visible: root.widgetType === "resources"
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        ResourceRing {
            Layout.fillWidth: true; Layout.fillHeight: true
            percent: root.cpuPct; tint: "#30D158"; caption: "CPU"
            fontFamily: root.fontFamily
            valueSize: root.widgetSize === "small" ? 18 : 16
        }
        ResourceRing {
            visible: root.widgetSize !== "small"
            Layout.fillWidth: true; Layout.fillHeight: true
            percent: root.ramPct; tint: "#0A84FF"; caption: "RAM"
            fontFamily: root.fontFamily; valueSize: 16
        }
        ResourceRing {
            visible: root.widgetSize === "large"
            Layout.fillWidth: true; Layout.fillHeight: true
            percent: root.diskPct; tint: "#FF9F0A"; caption: "DISK"
            fontFamily: root.fontFamily; valueSize: 16
        }
    }

    // ── 2. POMODORO ──
    ColumnLayout {
        visible: root.widgetType === "pomodoro"
        anchors.fill: parent
        anchors.margins: 14
        spacing: 6

        Text {
            text: root.pomoBreak ? "BREAK" : "FOCUS"
            color: root.pomoBreak ? "#30D158" : "#FF9F0A"
            font.family: root.fontFamily; font.pixelSize: 11; font.weight: Font.Bold
        }
        Text {
            text: root.fmtSec(root.pomoLeft)
            color: root.ink
            font.family: root.fontFamily; font.pixelSize: 32; font.weight: Font.Bold
            Layout.fillWidth: true
        }
        RowLayout {
            spacing: 8
            Rectangle {
                width: 64; height: 26; radius: 13
                color: root.pomoRunning ? "#FF453A" : "#30D158"
                Text {
                    anchors.centerIn: parent
                    text: root.pomoRunning ? "Pause" : "Start"
                    color: "#ffffff"; font.family: root.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.pomoRunning = !root.pomoRunning }
            }
            Rectangle {
                width: 54; height: 26; radius: 13
                color: Qt.rgba(1, 1, 1, 0.14)
                Text { anchors.centerIn: parent; text: "Reset"; color: root.ink; font.family: root.fontFamily; font.pixelSize: 11 }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.pomoRunning = false; root.pomoLeft = root.pomoTotal; }
                }
            }
        }
    }

    // ── 3. STOPWATCH ──
    ColumnLayout {
        visible: root.widgetType === "stopwatch"
        anchors.fill: parent
        anchors.margins: 14
        spacing: 6

        Text { text: "STOPWATCH"; color: "#64D2FF"; font.family: root.fontFamily; font.pixelSize: 11; font.weight: Font.Bold }
        Text {
            text: root.fmtSec(root.swSeconds)
            color: root.ink
            font.family: root.fontFamily; font.pixelSize: 32; font.weight: Font.Bold
        }
        RowLayout {
            spacing: 8
            Rectangle {
                width: 64; height: 26; radius: 13
                color: root.swRunning ? "#FF9F0A" : "#0A84FF"
                Text {
                    anchors.centerIn: parent
                    text: root.swRunning ? "Stop" : "Start"
                    color: "#ffffff"; font.family: root.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.swRunning = !root.swRunning }
            }
            Rectangle {
                width: 54; height: 26; radius: 13
                color: Qt.rgba(1, 1, 1, 0.14)
                Text { anchors.centerIn: parent; text: "Reset"; color: root.ink; font.family: root.fontFamily; font.pixelSize: 11 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.swRunning = false; root.swSeconds = 0; } }
            }
        }
    }

    // ── 4. QUOTE ──
    ColumnLayout {
        visible: root.widgetType === "quote"
        anchors.fill: parent
        anchors.margins: 14
        spacing: 6

        Text {
            text: "“" + root.quotes[root.quoteIdx % root.quotes.length].q + "”"
            color: root.ink
            font.family: root.fontFamily; font.pixelSize: 13; font.weight: Font.Medium
            wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.fillHeight: true
        }
        Text {
            text: "— " + root.quotes[root.quoteIdx % root.quotes.length].a
            color: root.muted
            font.family: root.fontFamily; font.pixelSize: 11
        }
        MouseArea {
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: root.quoteIdx = (root.quoteIdx + 1) % root.quotes.length
        }
    }

    // ── 5. TASKS ──
    ColumnLayout {
        visible: root.widgetType === "tasks"
        anchors.fill: parent
        anchors.margins: 14
        spacing: 5

        Text { text: "TASKS"; color: "#BF5AF2"; font.family: root.fontFamily; font.pixelSize: 11; font.weight: Font.Bold }
        Repeater {
            model: root.tasksList
            delegate: RowLayout {
                required property var modelData
                required property int index
                spacing: 6
                Rectangle {
                    width: 14; height: 14; radius: 7
                    color: modelData.done ? "#30D158" : "transparent"
                    border.width: 1.5; border.color: modelData.done ? "#30D158" : root.muted
                }
                Text {
                    text: modelData.text
                    color: modelData.done ? root.muted : root.ink
                    font.strikeout: modelData.done
                    font.family: root.fontFamily; font.pixelSize: 12
                    elide: Text.ElideRight; Layout.fillWidth: true
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var a = root.tasksList.slice();
                        a[index] = { text: a[index].text, done: !a[index].done };
                        root.tasksList = a;
                    }
                }
            }
        }
        Item { Layout.fillHeight: true }
    }

    // ── 6. NOTES ──
    ColumnLayout {
        visible: root.widgetType === "notes"
        anchors.fill: parent
        anchors.margins: 14
        spacing: 6

        Text { text: "NOTES"; color: "#FFD60A"; font.family: root.fontFamily; font.pixelSize: 11; font.weight: Font.Bold }
        Text {
            text: root.noteText
            color: root.ink
            font.family: root.fontFamily; font.pixelSize: 12
            wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.fillHeight: true
        }
    }
}
