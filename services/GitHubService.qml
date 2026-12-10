pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property var data: ({})
    property bool busy: collect.running
    property double lastRefresh: 0

    readonly property int today: root.data.today ?? 0
    readonly property int week: root.data.week ?? 0
    readonly property int streak: root.data.streak ?? 0
    readonly property int longestStreak: root.data.longestStreak ?? 0
    readonly property int total: root.data.total ?? 0
    readonly property var recentDays: root.data.recentDays ?? []
    readonly property string username: root.data.username ?? "RaunakxShrivastva"
    readonly property string avatarUrl: root.data.avatarUrl ?? ""

    readonly property string helper:
        String(Quickshell.shellDir).replace(/^file:\/\//, "") + "/bin/atoll-github-streak.py"

    readonly property string cachePath:
        (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/atoll/github_streak.json"

    property FileView cacheFile: FileView {
        path: root.cachePath
        watchChanges: true
        onLoaded: {
            try {
                var doc = JSON.parse(this.text());
                if (doc && typeof doc === "object") {
                    root.data = doc;
                }
            } catch (e) {}
        }
    }

    function refresh() {
        if (root.busy) return;
        root.lastRefresh = Date.now() / 1000;
        collect.command = [root.helper];
        collect.running = true;
    }

    property Process collect: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var doc = JSON.parse(this.text);
                    if (doc && typeof doc === "object") {
                        root.data = doc;
                    }
                } catch (e) {}
            }
        }
    }

    property Timer refreshTimer: Timer {
        interval: 15 * 60 * 1000 // 15 mins
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: {
        // Trigger initial fetch
        root.refresh();
    }
}
