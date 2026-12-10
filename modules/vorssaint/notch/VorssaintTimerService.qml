pragma Singleton
import QtQuick

Item {
    id: root

    property string mode: "timer" // "timer", "pomodoro", "stopwatch"
    property int selectedMinutes: 18
    property int secondsRemaining: 18 * 60
    property int initialSeconds: 18 * 60
    property bool isRunning: false
    property int stopwatchSeconds: 0

    // Pomodoro settings
    property int pomodoroFocusMinutes: 25
    property int pomodoroBreakMinutes: 5
    property string pomodoroPhase: "focus" // "focus", "break"
    property int pomodoroCompleted: 0
    property int pomodoroTotalSessions: 4

    readonly property string formattedTime: {
        if (mode === "stopwatch") {
            let totalM = Math.floor(stopwatchSeconds / 60);
            let s = stopwatchSeconds % 60;
            if (totalM >= 60) {
                let h = Math.floor(totalM / 60);
                let m = totalM % 60;
                return h + ":" + (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s);
            }
            return (totalM < 10 ? "0" + totalM : totalM) + ":" + (s < 10 ? "0" + s : s);
        } else {
            let totalM = Math.floor(secondsRemaining / 60);
            let s = secondsRemaining % 60;
            if (totalM >= 60) {
                let h = Math.floor(totalM / 60);
                let m = totalM % 60;
                return h + ":" + (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s);
            }
            return (totalM < 10 ? "0" + totalM : totalM) + ":" + (s < 10 ? "0" + s : s);
        }
    }

    readonly property real progress: {
        if (mode === "stopwatch") return 1.0;
        if (initialSeconds <= 0) return 0.0;
        return Math.max(0.0, Math.min(1.0, 1.0 - (secondsRemaining / initialSeconds)));
    }

    Timer {
        id: ticker
        interval: 1000
        repeat: true
        running: root.isRunning
        onTriggered: {
            if (root.mode === "stopwatch") {
                root.stopwatchSeconds++;
            } else {
                if (root.secondsRemaining > 0) {
                    root.secondsRemaining--;
                } else {
                    root.isRunning = false;
                    if (root.mode === "pomodoro") {
                        if (root.pomodoroPhase === "focus") {
                            root.pomodoroCompleted++;
                            root.pomodoroPhase = "break";
                            root.secondsRemaining = root.pomodoroBreakMinutes * 60;
                            root.initialSeconds = root.secondsRemaining;
                        } else {
                            root.pomodoroPhase = "focus";
                            root.secondsRemaining = root.pomodoroFocusMinutes * 60;
                            root.initialSeconds = root.secondsRemaining;
                        }
                    }
                }
            }
        }
    }

    function startTimer(seconds) {
        root.mode = "timer";
        root.secondsRemaining = seconds;
        root.initialSeconds = seconds;
        root.isRunning = true;
    }

    function startPomodoro() {
        root.mode = "pomodoro";
        root.pomodoroPhase = "focus";
        root.secondsRemaining = root.pomodoroFocusMinutes * 60;
        root.initialSeconds = root.secondsRemaining;
        root.isRunning = true;
    }

    function startStopwatch() {
        root.mode = "stopwatch";
        root.stopwatchSeconds = 0;
        root.isRunning = true;
    }

    function togglePause() {
        if (!root.isRunning && root.secondsRemaining <= 0 && root.mode !== "stopwatch") {
            root.secondsRemaining = root.selectedMinutes * 60;
            root.initialSeconds = root.secondsRemaining;
        }
        root.isRunning = !root.isRunning;
    }

    function reset() {
        root.isRunning = false;
        root.secondsRemaining = root.selectedMinutes * 60;
        root.initialSeconds = root.secondsRemaining;
        root.stopwatchSeconds = 0;
    }

    function setMode(newMode) {
        if (root.mode === newMode) return;
        root.reset();
        root.mode = newMode;
        if (newMode === "pomodoro") {
            root.secondsRemaining = root.pomodoroFocusMinutes * 60;
            root.initialSeconds = root.secondsRemaining;
        } else if (newMode === "timer") {
            root.secondsRemaining = root.selectedMinutes * 60;
            root.initialSeconds = root.secondsRemaining;
        }
    }
}
