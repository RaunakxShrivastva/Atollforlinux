import ".."
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root

    implicitHeight: 175
    implicitWidth: parent.width

    property bool showingModeMenu: false

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // ── 1. Top Bar: "Timer ⌄" Dropdown & Start/Pause Button (1:1 1615f698.jpg) ──
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            z: 25

            // Mode Dropdown Selector Pill
            Rectangle {
                id: modePill
                height: 28
                implicitWidth: modeRow.implicitWidth + 18
                radius: 14
                color: modeMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.color: root.showingModeMenu ? "#ff9f0a" : Qt.rgba(1.0, 1.0, 1.0, 0.14)
                border.width: 1

                RowLayout {
                    id: modeRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        text: {
                            if (VorssaintTimerService.mode === "pomodoro") return "Pomodoro";
                            if (VorssaintTimerService.mode === "stopwatch") return "Stopwatch";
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

            // Reset / Cancel Button (visible when running or paused/elapsed)
            Rectangle {
                visible: VorssaintTimerService.isRunning || (VorssaintTimerService.secondsRemaining < VorssaintTimerService.initialSeconds && VorssaintTimerService.mode !== "stopwatch") || (VorssaintTimerService.mode === "stopwatch" && VorssaintTimerService.stopwatchSeconds > 0)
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
                    onClicked: VorssaintTimerService.reset()
                }
            }

            // Orange Pill Start / Pause Button
            Rectangle {
                width: 68
                height: 28
                radius: 14
                color: VorssaintTimerService.isRunning ? "#ff453a" : "#e65100"

                Behavior on color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    text: VorssaintTimerService.isRunning ? "Pause" : "Start"
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    color: "#ffffff"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (VorssaintTimerService.mode === "stopwatch") {
                            VorssaintTimerService.togglePause();
                        } else if (VorssaintTimerService.mode === "pomodoro") {
                            VorssaintTimerService.togglePause();
                        } else {
                            if (VorssaintTimerService.isRunning) {
                                VorssaintTimerService.togglePause();
                            } else {
                                var s = VorssaintTimerService.secondsRemaining > 0 
                                    ? VorssaintTimerService.secondsRemaining 
                                    : VorssaintTimerService.selectedMinutes * 60;
                                VorssaintTimerService.startTimer(s);
                            }
                        }
                    }
                }
            }
        }

        // ── 2. Mode Content ──
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // TIMER & POMODORO: Magnifying Ruler Scrubber & Large Digital Time
            RowLayout {
                anchors.fill: parent
                visible: VorssaintTimerService.mode !== "stopwatch"
                spacing: 12

                // Fish-Eye Magnifying Ruler
                VorssaintTimerRuler {
                    id: ruler
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    value: VorssaintTimerService.isRunning 
                        ? (VorssaintTimerService.secondsRemaining / 60.0)
                        : VorssaintTimerService.selectedMinutes
                    enabled: !VorssaintTimerService.isRunning
                    opacity: VorssaintTimerService.isRunning ? 0.75 : 1.0

                    onUserChanged: function(mins) {
                        VorssaintTimerService.selectedMinutes = mins;
                        if (!VorssaintTimerService.isRunning) {
                            VorssaintTimerService.secondsRemaining = mins * 60;
                            VorssaintTimerService.initialSeconds = mins * 60;
                        }
                    }
                }

                // Digital Time Readout (e.g. 18:00)
                ColumnLayout {
                    Layout.preferredWidth: 80
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    Text {
                        text: VorssaintTimerService.formattedTime
                        font.pixelSize: 24
                        font.bold: true
                        color: "#ff9f0a"
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        visible: VorssaintTimerService.mode === "pomodoro"
                        text: VorssaintTimerService.pomodoroPhase === "focus" ? "Focus" : "Break"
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
                visible: VorssaintTimerService.mode === "stopwatch"
                spacing: 6

                Text {
                    text: VorssaintTimerService.formattedTime
                    font.pixelSize: 42
                    font.bold: true
                    color: "#ff9f0a"
                    Layout.alignment: Qt.AlignHCenter
                }

                Text {
                    text: VorssaintTimerService.isRunning ? "Stopwatch Active" : "Stopwatch"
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
        anchors.topMargin: 46
        anchors.left: parent.left
        anchors.leftMargin: 14
        width: 145
        height: modeCol.implicitHeight + 12
        radius: 12
        visible: root.showingModeMenu
        color: Qt.rgba(0.12, 0.12, 0.14, 0.98)
        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.18)
        border.width: 1
        z: 50

        // Backdrop blur / drop shadow
        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: 14
            color: "transparent"
            border.color: Qt.rgba(0.0, 0.0, 0.0, 0.4)
            border.width: 2
            z: -1
        }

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
                    readonly property bool isCurrent: VorssaintTimerService.mode === modelData.id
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
                            color: isCurrent ? "#ff9f0a" : "#ffffff"
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: isCurrent
                            text: "✓"
                            font.pixelSize: 11
                            font.bold: true
                            color: "#ff9f0a"
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            VorssaintTimerService.setMode(modelData.id);
                            root.showingModeMenu = false;
                        }
                    }
                }
            }
        }
    }
}
