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
 * GitHub Streak & Contribution Activity Detail Panel.
 * Shows detailed streak stats, user profile link, and a large interactive heat map.
 */
Item {
    id: panel

    property var host: null
    readonly property var tile: panel.host?.tile ?? null

    readonly property var gh: (typeof AtollServices !== "undefined" && AtollServices.GitHubService)
        ? AtollServices.GitHubService
        : null

    implicitWidth: 380
    implicitHeight: 330

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        // ── Top User & Action Strip ─────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // GitHub Icon / Avatar
            Rectangle {
                width: 36
                height: 36
                radius: 18
                color: Qt.rgba(1, 1, 1, 0.12)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.20)

                StyledImage {
                    anchors.fill: parent
                    anchors.margins: 2
                    visible: (panel.gh?.avatarUrl ?? "") !== ""
                    source: panel.gh?.avatarUrl ?? ""
                    layer.enabled: true
                }

                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: (panel.gh?.avatarUrl ?? "") === ""
                    text: "code"
                    iconSize: 20
                    color: "#ffffff"
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: panel.gh?.username || "RaunakxShrivastva"
                    font.pixelSize: 14
                    font.weight: Font.Bold
                    color: "#ffffff"
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: Translation.tr("GitHub Contributions")
                    font.pixelSize: 11
                    color: Qt.rgba(1, 1, 1, 0.60)
                }
            }

            // Refresh Button
            Rectangle {
                implicitWidth: 30
                implicitHeight: 30
                radius: 15
                color: refreshHover.hovered ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.12)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.22)
                scale: refreshTap.pressed ? 0.92 : 1.0

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "refresh"
                    iconSize: 16
                    color: "#ffffff"
                }

                HoverHandler { id: refreshHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    id: refreshTap
                    onTapped: {
                        if (panel.gh)
                            panel.gh.refresh();
                    }
                }
            }
        }

        // ── 3 Stats Cards: Streak, Longest, Total ───────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // Current Streak
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 64
                radius: 12
                color: Qt.rgba(1, 1, 1, 0.08)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.15)

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 2
                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 3
                        StyledText { text: "🔥"; font.pixelSize: 13 }
                        StyledText {
                            text: String(panel.gh?.streak ?? 0)
                            font.pixelSize: 16
                            font.weight: Font.Bold
                            color: "#ffffff"
                        }
                    }
                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Translation.tr("Current Streak")
                        font.pixelSize: 10
                        color: Qt.rgba(1, 1, 1, 0.6)
                    }
                }
            }

            // Longest Streak
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 64
                radius: 12
                color: Qt.rgba(1, 1, 1, 0.08)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.15)

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 2
                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 3
                        StyledText { text: "🏆"; font.pixelSize: 13 }
                        StyledText {
                            text: String(panel.gh?.longestStreak ?? 0)
                            font.pixelSize: 16
                            font.weight: Font.Bold
                            color: "#ffffff"
                        }
                    }
                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Translation.tr("Longest Streak")
                        font.pixelSize: 10
                        color: Qt.rgba(1, 1, 1, 0.6)
                    }
                }
            }

            // Total Contributions
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 64
                radius: 12
                color: Qt.rgba(1, 1, 1, 0.08)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.15)

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 2
                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 3
                        StyledText { text: "📊"; font.pixelSize: 13 }
                        StyledText {
                            text: String(panel.gh?.total ?? 0)
                            font.pixelSize: 16
                            font.weight: Font.Bold
                            color: "#ffffff"
                        }
                    }
                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Translation.tr("Total (Year)")
                        font.pixelSize: 10
                        color: Qt.rgba(1, 1, 1, 0.6)
                    }
                }
            }
        }

        // ── Recent Heat Map Section ────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: Qt.rgba(0, 0, 0, 0.35)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    StyledText {
                        text: Translation.tr("Recent Activity (52 days)")
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: Qt.rgba(1, 1, 1, 0.8)
                    }
                    Item { Layout.fillWidth: true }
                    Row {
                        spacing: 3
                        StyledText { text: "Less"; font.pixelSize: 9; color: Qt.rgba(1, 1, 1, 0.5) }
                        Rectangle { width: 8; height: 8; radius: 4; color: "#1b2028" }
                        Rectangle { width: 8; height: 8; radius: 4; color: "#0e4429" }
                        Rectangle { width: 8; height: 8; radius: 4; color: "#006d32" }
                        Rectangle { width: 8; height: 8; radius: 4; color: "#26a641" }
                        Rectangle { width: 8; height: 8; radius: 4; color: "#39d353" }
                        StyledText { text: "More"; font.pixelSize: 9; color: Qt.rgba(1, 1, 1, 0.5) }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Grid {
                        id: detailGrid
                        anchors.centerIn: parent
                        columns: 13
                        rows: 4
                        spacing: 5

                        Repeater {
                            model: (panel.gh?.recentDays && panel.gh.recentDays.length > 0)
                                ? panel.gh.recentDays.slice(-52)
                                : []
                            delegate: Rectangle {
                                id: detailDot
                                required property var modelData
                                width: 14
                                height: 14
                                radius: 7
                                color: modelData.color || "#1b2028"

                                scale: dotH.hovered ? 1.3 : 1.0
                                z: dotH.hovered ? 10 : 1

                                Behavior on scale {
                                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                                }

                                HoverHandler { id: dotH; cursorShape: Qt.PointingHandCursor }

                                StyledToolTip {
                                    visible: dotH.hovered && modelData.date !== ""
                                    text: modelData.date + ": " + modelData.count + " contributions"
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Open GitHub Profile Button ──────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 34
            radius: 8
            color: openHover.hovered ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.18)
            scale: openTap.pressed ? 0.97 : 1.0

            RowLayout {
                anchors.centerIn: parent
                spacing: 6
                MaterialSymbol {
                    text: "open_in_new"
                    iconSize: 14
                    color: "#ffffff"
                }
                StyledText {
                    text: Translation.tr("Open GitHub Profile")
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: "#ffffff"
                }
            }

            HoverHandler { id: openHover; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                id: openTap
                onTapped: {
                    var u = panel.gh?.username || "RaunakxShrivastva";
                    Quickshell.execDetached(["xdg-open", "https://github.com/" + u]);
                    panel.host?.closePanel();
                }
            }
        }
    }
}
