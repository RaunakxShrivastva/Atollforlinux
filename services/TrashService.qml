pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Trash Service for Atoll Dock.
// Tracks trash items count, provides authentic macOS trash icons (light/dark 3D),
// opening trash folder, and emptying trash.
Singleton {
    id: root

    property int count: 0
    property bool isEmpty: count === 0

    readonly property string iconPath: "file://" + Quickshell.shellPath("assets/ii/icons/macos-trash.png")
    readonly property string darkIconPath: "file://" + Quickshell.shellPath("assets/ii/icons/macos-trash-dark.png")

    Process {
        id: countProc
        command: ["bash", "-c", "ls -1 ~/.local/share/Trash/files 2>/dev/null | wc -l"]
        stdout: SplitParser {
            onRead: data => {
                var c = parseInt(String(data).trim());
                if (!isNaN(c)) {
                    root.count = c;
                }
            }
        }
    }

    Process {
        id: emptyProc
        command: ["bash", "-c", "rm -rf ~/.local/share/Trash/files/* ~/.local/share/Trash/info/* 2>/dev/null"]
        onExited: {
            root.refresh();
        }
    }

    Timer {
        id: pollTimer
        interval: 30000 // 30 seconds
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    function refresh() {
        if (!countProc.running) {
            countProc.running = true;
        }
    }

    function openTrash() {
        Quickshell.execDetached(["xdg-open", "trash:///"]);
    }

    function emptyTrash() {
        if (!emptyProc.running) {
            emptyProc.running = true;
        }
    }

    Component.onCompleted: {
        root.refresh();
    }
}
