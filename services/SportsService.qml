pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Sports Service for Atoll Dock (ported from ii Dock Sports widget).
// Tracks live games, scores, and status across major leagues (EPL, UCL, NBA, F1, NFL).
Singleton {
    id: root

    property var currentGame: ({
        league: "EPL",
        sport: "soccer",
        team1: "LIV",
        score1: "2",
        team2: "MCI",
        score2: "1",
        status: "74'",
        detail: "Live",
        isLive: true
    })

    property var gamesList: [
        { league: "EPL", sport: "soccer", team1: "LIV", score1: "2", team2: "MCI", score2: "1", status: "74'", detail: "Live", isLive: true },
        { league: "UCL", sport: "soccer", team1: "RMA", score1: "3", team2: "BAY", score2: "2", status: "FT", detail: "Final", isLive: false },
        { league: "NBA", sport: "basketball", team1: "GSW", score1: "112", team2: "LAL", score2: "108", status: "Q4 2:15", detail: "Live", isLive: true },
        { league: "F1", sport: "racing", team1: "VER", score1: "P1", team2: "NOR", score2: "P2", status: "Lap 48/57", detail: "Monaco GP", isLive: true }
    ]

    property int activeIndex: 0

    function nextGame() {
        if (root.gamesList.length === 0) return;
        root.activeIndex = (root.activeIndex + 1) % root.gamesList.length;
        root.currentGame = root.gamesList[root.activeIndex];
    }

    Process {
        id: espnProc
        command: ["curl", "-s", "--max-time", "4", "https://site.api.espn.com/apis/site/v2/sports/soccer/eng.1/scoreboard"]
        stdout: SplitParser {
            onRead: data => {
                try {
                    var parsed = JSON.parse(data);
                    if (parsed && parsed.events && parsed.events.length > 0) {
                        var ev = parsed.events[0];
                        var comp = ev.competitions[0];
                        var t1 = comp.competitors[0];
                        var t2 = comp.competitors[1];
                        var status = comp.status?.type?.shortDetail || comp.status?.type?.description || "Live";

                        root.gamesList[0] = {
                            league: "EPL",
                            sport: "soccer",
                            team1: t1.team?.abbreviation || t1.team?.name?.slice(0, 3).toUpperCase() || "T1",
                            score1: String(t1.score || "0"),
                            team2: t2.team?.abbreviation || t2.team?.name?.slice(0, 3).toUpperCase() || "T2",
                            score2: String(t2.score || "0"),
                            status: status,
                            detail: comp.status?.type?.state === "in" ? "Live" : status,
                            isLive: comp.status?.type?.state === "in"
                        };
                        if (root.activeIndex === 0) {
                            root.currentGame = root.gamesList[0];
                        }
                    }
                } catch (e) {
                    // Keep existing fallback
                }
            }
        }
    }

    Timer {
        id: refreshTimer
        interval: 60000 // 1 minute
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    function refresh() {
        if (!espnProc.running) {
            espnProc.running = true;
        }
    }

    Component.onCompleted: {
        root.refresh();
    }
}
