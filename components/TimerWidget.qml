import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../theme"
import "../services"

Item {
    id: root

    property string formattedTime: "18:00"
    property bool isRunning: false
    property string timerMode: "timer" // "timer", "pomodoro", "stopwatch"
    property int selectedMinutes: 18
    property int secondsRemaining: 18 * 60
    property string pomodoroPhase: "focus"
    property var presets: [
        { name: "Focus", duration: 1500, color: "#ff6000" },
        { name: "Break", duration: 300, color: "#30d158" },
        { name: "Deep Work", duration: 2700, color: "#bf5af2" }
    ]
    property string displayMode: "tab"

    property bool showingModeMenu: false

    function fmt(sec) {
        var m = Math.floor(sec / 60);
        var s = sec % 60;
        return (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s);
    }

    function fmtDuration(sec) {
        var m = Math.floor(sec / 60);
        var s = sec % 60;
        if (s === 0) return m + "m";
        return (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s);
    }

    signal startTimer(int seconds)
    signal startPomodoro()
    signal startStopwatch()
    signal togglePause()
    signal resetTimer()
    signal setMode(string mode)
    signal setMinutes(int minutes)

    anchors.fill: parent
    anchors.margins: 6

    // Full-screen click-away dismissal for floating mode dropdown menu
    MouseArea {
        anchors.fill: parent
        visible: root.showingModeMenu
        z: 40
        onClicked: root.showingModeMenu = false
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // ── 1. Top Bar: "Timer ⌄" Pill, Cancel Button & Orange Start/Pause Pill ──
        RowLayout {
            id: topBar
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            spacing: 8
            z: 25

            // Mode Dropdown Selector Pill
            Rectangle {
                id: modePill
                height: 28
                implicitWidth: modeRow.implicitWidth + 18
                radius: 14
                color: modeMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.color: root.showingModeMenu ? "#ff6000" : Qt.rgba(1.0, 1.0, 1.0, 0.14)
                border.width: 1

                RowLayout {
                    id: modeRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        text: {
                            if (root.timerMode === "pomodoro") return "Pomodoro";
                            if (root.timerMode === "stopwatch") return "Stopwatch";
                            return "Timer";
                        }
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: "#ffffff"
                    }

                    Text {
                        text: "⌄"
                        font.pixelSize: 11
                        font.bold: true
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.75)
                    }
                }

                MouseArea {
                    id: modeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showingModeMenu = !root.showingModeMenu
                }
            }

            Item { Layout.fillWidth: true }

            // Reset / Cancel Button (visible when running or active)
            Rectangle {
                visible: root.isRunning || (root.timerMode === "stopwatch" && root.formattedTime !== "00:00") || (root.timerMode !== "stopwatch" && root.secondsRemaining < (root.selectedMinutes * 60))
                width: 28
                height: 28
                radius: 14
                color: cancelMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : Qt.rgba(1.0, 1.0, 1.0, 0.10)

                Text {
                    anchors.centerIn: parent
                    text: "✕"
                    font.pixelSize: 11
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.85)
                }

                MouseArea {
                    id: cancelMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.resetTimer()
                }
            }

            // Orange Pill Start / Pause Button
            Rectangle {
                width: 68
                height: 28
                radius: 14
                color: root.isRunning ? "#ff453a" : "#e65100"

                Behavior on color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    text: root.isRunning ? "Pause" : "Start"
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    color: "#ffffff"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.timerMode === "stopwatch") {
                            if (!root.isRunning && root.formattedTime === "00:00") {
                                root.startStopwatch();
                            } else {
                                root.togglePause();
                            }
                        } else if (root.timerMode === "pomodoro") {
                            if (!root.isRunning && root.secondsRemaining <= 0) {
                                root.startPomodoro();
                            } else {
                                root.togglePause();
                            }
                        } else {
                            if (root.isRunning) {
                                root.togglePause();
                            } else {
                                var s = root.secondsRemaining > 0 ? root.secondsRemaining : (root.selectedMinutes * 60);
                                root.startTimer(s);
                            }
                        }
                    }
                }
            }
        }

        // ── 2. Middle Section: Magnifying Ruler Scrubber & Large Digital Time ──
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 56

            // TIMER & POMODORO: Fish-Eye Magnifying Ruler + Digital Readout
            RowLayout {
                anchors.fill: parent
                visible: root.timerMode !== "stopwatch"
                spacing: 12

                // Fish-Eye Magnifying Ruler Item
                Item {
                    id: rulerBox
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    readonly property real spacing: 14.0
                    readonly property int minValue: 1
                    readonly property int maxValue: 720 // Up to 12 hours (never stuck at 120m)

                    property real dragAccumulator: root.selectedMinutes
                    property real rulerVal: rulerDragArea.isDragging
                        ? dragAccumulator
                        : (root.isRunning ? (root.secondsRemaining / 60.0) : root.selectedMinutes)

                    Canvas {
                        id: rulerCanvas
                        anchors.fill: parent
                        renderTarget: Canvas.FramebufferObject

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.reset();

                            var w = width;
                            var h = height;
                            if (w <= 0 || h <= 0) return;

                            var midX = w / 2;
                            var rulerBottom = h - 12;
                            var curVal = rulerBox.rulerVal;

                            var minVisible = Math.max(rulerBox.minValue, Math.floor(curVal - (midX / rulerBox.spacing) - 2));
                            var maxVisible = Math.min(rulerBox.maxValue, Math.ceil(curVal + (midX / rulerBox.spacing) + 2));

                            for (var m = minVisible; m <= maxVisible; ++m) {
                                var x = midX + (m - curVal) * rulerBox.spacing;
                                if (x < -20 || x > w + 20) continue;

                                var dist = Math.abs(x - midX);
                                var bell = (dist < 85.0) ? Math.cos(dist / 85.0 * Math.PI * 0.5) : 0.0;
                                var isMajor = (m % 5 === 0);
                                var edgeFade = Math.max(0.0, Math.min(1.0, Math.min(x, w - x) / 36.0));

                                // 1. Numbers for multiples of 5
                                if (isMajor) {
                                    var fontSize = Math.round(11 + bell * 3);
                                    ctx.font = "bold " + fontSize + "px sans-serif";
                                    ctx.textAlign = "center";
                                    ctx.textBaseline = "top";
                                    var textAlpha = edgeFade * (0.50 + bell * 0.50);
                                    ctx.fillStyle = "rgba(255, 96, 0, " + textAlpha + ")";
                                    ctx.fillText(String(m), x, 2 + (1.0 - bell) * 2);
                                }

                                // 2. Vertical Ticks
                                var baseH = isMajor ? 18 : 10;
                                var tickH = baseH + bell * 12;
                                var tickW = isMajor ? (2.0 + bell * 1.5) : (1.2 + bell * 0.8);
                                var tickAlpha = edgeFade * (isMajor ? (0.60 + bell * 0.40) : (0.25 + bell * 0.55));
                                ctx.fillStyle = "rgba(255, 96, 0, " + tickAlpha + ")";

                                var tickY = rulerBottom - tickH;
                                ctx.beginPath();
                                var r = tickW / 2;
                                ctx.rect(x - r, tickY, tickW, tickH);
                                ctx.fill();
                            }

                            // 3. Center Target Needle (▲)
                            ctx.fillStyle = "#ff6000";
                            ctx.beginPath();
                            ctx.moveTo(midX, h - 14);
                            ctx.lineTo(midX - 5, h - 3);
                            ctx.lineTo(midX + 5, h - 3);
                            ctx.closePath();
                            ctx.fill();
                        }
                    }

                    MouseArea {
                        id: rulerDragArea
                        anchors.fill: parent
                        enabled: !root.isRunning
                        preventStealing: true
                        cursorShape: Qt.SizeHorCursor
                        property real lastX: 0
                        property real pressStartX: 0
                        property bool isDragging: false
                        property bool hasDragged: false

                        onPressed: function(mouse) {
                            lastX = mouse.x;
                            pressStartX = mouse.x;
                            hasDragged = false;
                            isDragging = true;
                            rulerBox.dragAccumulator = root.isRunning ? (root.secondsRemaining / 60.0) : root.selectedMinutes;
                        }

                        onPositionChanged: function(mouse) {
                            if (pressed && isDragging) {
                                var dist = Math.abs(mouse.x - pressStartX);
                                if (dist > 3) hasDragged = true;
                                var dx = mouse.x - lastX;
                                lastX = mouse.x;
                                // Smooth 1:1 linear tracking without erratic acceleration
                                rulerBox.dragAccumulator -= (dx / rulerBox.spacing);
                                rulerBox.dragAccumulator = Math.max(rulerBox.minValue, Math.min(rulerBox.maxValue, rulerBox.dragAccumulator));
                                
                                var m = Math.round(rulerBox.dragAccumulator);
                                if (m !== root.selectedMinutes) {
                                    root.selectedMinutes = m;
                                    root.setMinutes(m);
                                }
                                rulerCanvas.requestPaint();
                            }
                        }

                        onReleased: {
                            isDragging = false;
                            rulerBox.dragAccumulator = Math.round(rulerBox.dragAccumulator);
                            root.selectedMinutes = Math.round(rulerBox.dragAccumulator);
                            root.setMinutes(root.selectedMinutes);
                            rulerCanvas.requestPaint();
                        }

                        onCanceled: {
                            isDragging = false;
                            rulerCanvas.requestPaint();
                        }

                        onClicked: function(mouse) {
                            // If the user was dragging/sliding, DO NOT process click (prevents jumping back/forth)
                            if (hasDragged) return;

                            var midX = width / 2;
                            var targetM = rulerBox.rulerVal + (mouse.x - midX) / rulerBox.spacing;
                            targetM = Math.max(rulerBox.minValue, Math.min(rulerBox.maxValue, Math.round(targetM)));
                            rulerBox.dragAccumulator = targetM;
                            root.selectedMinutes = targetM;
                            root.setMinutes(targetM);
                            rulerCanvas.requestPaint();
                        }

                        onWheel: function(wheel) {
                            // Support both trackpad swipe and mouse wheel smoothly
                            var dx = (wheel.pixelDelta && wheel.pixelDelta.x !== 0) ? -wheel.pixelDelta.x : 0;
                            var dy = (wheel.pixelDelta && wheel.pixelDelta.y !== 0) ? wheel.pixelDelta.y : wheel.angleDelta.y;
                            var delta = (dx !== 0) ? (dx / 12) : (dy / 24);
                            if (Math.abs(delta) < 0.2) return;
                            rulerBox.dragAccumulator -= delta;
                            rulerBox.dragAccumulator = Math.max(rulerBox.minValue, Math.min(rulerBox.maxValue, rulerBox.dragAccumulator));
                            var m = Math.round(rulerBox.dragAccumulator);
                            if (m !== root.selectedMinutes) {
                                root.selectedMinutes = m;
                                root.setMinutes(m);
                            }
                            rulerCanvas.requestPaint();
                            wheel.accepted = true;
                        }
                    }

                    Connections {
                        target: root
                        function onSelectedMinutesChanged() {
                            if (!rulerDragArea.isDragging) {
                                rulerBox.dragAccumulator = root.selectedMinutes;
                            }
                            rulerCanvas.requestPaint();
                        }
                        function onSecondsRemainingChanged() {
                            rulerCanvas.requestPaint();
                        }
                    }
                }

                // Digital Time Readout (e.g. 18:00 or 2:00:00)
                ColumnLayout {
                    Layout.preferredWidth: 104
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    Text {
                        text: root.formattedTime
                        font.pixelSize: root.formattedTime.length > 5 ? 20 : 24
                        font.bold: true
                        color: "#ff6000"
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        visible: root.timerMode === "pomodoro"
                        text: root.pomodoroPhase === "focus" ? "Focus" : "Break"
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.50)
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }

            // STOPWATCH: Centered Large Digital Readout
            ColumnLayout {
                anchors.centerIn: parent
                visible: root.timerMode === "stopwatch"
                spacing: 4

                Text {
                    text: root.formattedTime
                    font.pixelSize: 38
                    font.bold: true
                    color: "#ff6000"
                    Layout.alignment: Qt.AlignHCenter
                }

                Text {
                    text: root.isRunning ? "Stopwatch Active" : "Stopwatch"
                    font.pixelSize: 11
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.45)
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }


    }

    // ── Floating Dropdown Menu for Mode Selection (Timer, Pomodoro, Stopwatch) ──
    Rectangle {
        id: modeDropdown
        anchors.top: parent.top
        anchors.topMargin: 38
        anchors.left: parent.left
        width: 145
        height: modeCol.implicitHeight + 10
        radius: 12
        visible: root.showingModeMenu
        color: Qt.rgba(0.12, 0.12, 0.14, 0.98)
        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.18)
        border.width: 1
        z: 50

        ColumnLayout {
            id: modeCol
            anchors.fill: parent
            anchors.margins: 5
            spacing: 2

            Repeater {
                model: [
                    { id: "timer", title: "Timer", icon: "⏱" },
                    { id: "pomodoro", title: "Pomodoro", icon: "🍅" },
                    { id: "stopwatch", title: "Stopwatch", icon: "⏱" }
                ]

                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    height: 28
                    radius: 8
                    readonly property bool isCurrent: root.timerMode === modelData.id
                    color: itemMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.14) : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            text: modelData.icon
                            font.pixelSize: 12
                        }

                        Text {
                            text: modelData.title
                            font.pixelSize: 12
                            font.weight: isCurrent ? Font.Bold : Font.Normal
                            color: isCurrent ? "#ff6000" : "#ffffff"
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: isCurrent
                            text: "✓"
                            font.pixelSize: 11
                            font.bold: true
                            color: "#ff6000"
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.timerMode = modelData.id;
                            root.setMode(modelData.id);
                            root.showingModeMenu = false;
                        }
                    }
                }
            }
        }
    }
}
