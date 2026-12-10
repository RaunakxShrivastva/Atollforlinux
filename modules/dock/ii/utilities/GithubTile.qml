import QtQuick
import QtQuick.Layouts
import stage.modules.common.functions
import stage.modules.common.widgets
import stage.services
import Ryoku.Ui.Singletons
import "../../../../services" as AtollServices
import "../clock"
import ".."

/**
 * GitHub Streak & Contribution heat-map dock widget.
 * Matches the Apple dark glass boxy design with today/week/streak stats
 * and a 4x13 grid of circular green activity dots.
 */
UtilityTile {
    id: tile

    readonly property var gh: (typeof AtollServices !== "undefined" && AtollServices.GitHubService)
        ? AtollServices.GitHubService
        : null

    readonly property int todayCount: tile.gh?.today ?? 0
    readonly property int weekCount: tile.gh?.week ?? 0
    readonly property int streakCount: tile.gh?.streak ?? 0
    readonly property var recentDays: (tile.gh?.recentDays && tile.gh.recentDays.length > 0)
        ? tile.gh.recentDays
        : tile.defaultRecentDays()

    function defaultRecentDays() {
        var list = [];
        var cols = ["#1b2028", "#0e4429", "#006d32", "#26a641", "#39d353"];
        for (var i = 0; i < 52; i++) {
            var lvl = (i % 7 === 0 || i % 5 === 0) ? 0 : ((i % 4) + 1);
            list.push({ date: "", count: lvl * 2, level: lvl, color: cols[lvl] });
        }
        return list;
    }

    customRadius: 8
    surfaceColor: tile.hovered ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : Qt.rgba(1.0, 1.0, 1.0, 0.12)
    borderColor: tile.hovered ? Qt.rgba(1.0, 1.0, 1.0, 0.38) : Qt.rgba(1.0, 1.0, 1.0, 0.24)
    borderWidth: 1
    contentColor: "#ffffff"

    tooltipText: Translation.tr("GitHub Streak · %1 days (Total: %2)").arg(tile.streakCount).arg(tile.gh?.total ?? 0)
    panelSubtitle: Translation.tr("%1 · %2 streak").arg(tile.gh?.username || "GitHub").arg(tile.streakCount)
    panelWidth: 380

    // ── SQUARE FACE: Compact Streak & Mini Heat Map ───────────────────────
    Item {
        anchors.fill: parent
        visible: !tile.wide

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 2

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 2
                StyledText {
                    text: "🔥"
                    font.pixelSize: Math.max(9, Math.round(tile.height * 0.22))
                }
                StyledText {
                    text: String(tile.streakCount)
                    font.pixelSize: Math.max(10, Math.round(tile.height * 0.26))
                    font.weight: Font.Bold
                    color: "#ffffff"
                }
            }

            // Compact 4x4 dot cluster
            Grid {
                Layout.alignment: Qt.AlignHCenter
                columns: 4
                spacing: 2

                Repeater {
                    model: tile.recentDays.slice(-16)
                    delegate: Rectangle {
                        required property var modelData
                        width: Math.max(3, Math.round(tile.height * 0.08))
                        height: width
                        radius: width / 2
                        color: (modelData.level === 0 || !modelData.level) ? Qt.rgba(1.0, 1.0, 1.0, 0.15) : (modelData.color || "#26a641")
                    }
                }
            }
        }
    }

    // ── WIDE FACE: Exactly matching user image ─────────────────────────────
    Item {
        anchors.fill: parent
        anchors.topMargin: 4
        anchors.bottomMargin: 4
        anchors.leftMargin: 9
        anchors.rightMargin: 9
        visible: tile.wide
        clip: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 2

            // ── TOP ROW STATS: [5 today]    [23 week]    [🔥 1 streak] ──────
            RowLayout {
                Layout.fillWidth: true
                spacing: 0

                // Today
                Row {
                    spacing: 3
                    StyledText {
                        text: String(tile.todayCount)
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: "#ffffff"
                    }
                    StyledText {
                        text: Translation.tr("today")
                        font.pixelSize: 10
                        font.weight: Font.Normal
                        color: Qt.rgba(1, 1, 1, 0.65)
                    }
                }

                Item { Layout.fillWidth: true }

                // Week
                Row {
                    spacing: 3
                    StyledText {
                        text: String(tile.weekCount)
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: "#ffffff"
                    }
                    StyledText {
                        text: Translation.tr("week")
                        font.pixelSize: 10
                        font.weight: Font.Normal
                        color: Qt.rgba(1, 1, 1, 0.65)
                    }
                }

                Item { Layout.fillWidth: true }

                // Streak
                Row {
                    spacing: 2
                    StyledText {
                        text: "🔥"
                        font.pixelSize: 11
                    }
                    StyledText {
                        text: String(tile.streakCount)
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: "#ffffff"
                    }
                    StyledText {
                        text: Translation.tr("streak")
                        font.pixelSize: 10
                        font.weight: Font.Normal
                        color: Qt.rgba(1, 1, 1, 0.65)
                    }
                }
            }

            // ── BOTTOM AREA: 4 rows x 13 columns Contribution Grid ──────────
            Item {
                id: gridContainer
                Layout.fillWidth: true
                Layout.fillHeight: true

                readonly property real dotSize: Math.max(3.5, Math.min(5.5, Math.floor((gridContainer.height - 3 * 2) / 4)))

                Grid {
                    anchors.centerIn: parent
                    columns: 13
                    rows: 4
                    spacing: 2

                    Repeater {
                        model: tile.recentDays.slice(-52)
                        delegate: Rectangle {
                            id: dot
                            required property var modelData
                            required property int index
                            width: gridContainer.dotSize
                            height: gridContainer.dotSize
                            radius: width / 2
                            color: (modelData.level === 0 || !modelData.level) ? Qt.rgba(1.0, 1.0, 1.0, 0.15) : (modelData.color || "#26a641")

                            scale: dotHover.hovered ? 1.4 : 1.0
                            z: dotHover.hovered ? 10 : 1

                            Behavior on scale {
                                NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                            }

                            HoverHandler {
                                id: dotHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            StyledToolTip {
                                visible: dotHover.hovered && modelData.date !== ""
                                text: modelData.date + ": " + modelData.count + " contribution" + (modelData.count === 1 ? "" : "s")
                            }
                        }
                    }
                }
            }
        }
    }
}
