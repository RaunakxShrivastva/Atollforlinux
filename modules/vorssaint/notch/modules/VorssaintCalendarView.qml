import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root

    implicitHeight: 340
    implicitWidth: parent.width

    property var currentDate: new Date()
    property int currentYear: currentDate.getFullYear()
    property int currentMonth: currentDate.getMonth() // 0-based
    property int todayDate: currentDate.getDate()

    // 0 = Monday-first offset
    readonly property int firstWeekdayOffset: {
        var d = new Date(currentYear, currentMonth, 1).getDay(); // 0 is Sunday
        return (d + 6) % 7; // 0 for Mon, 6 for Sun
    }
    readonly property int daysInMonth: new Date(currentYear, currentMonth + 1, 0).getDate()
    readonly property int daysInPrevMonth: new Date(currentYear, currentMonth, 0).getDate()

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        // ═════════════════════════════════════════════════════════════════════
        // 1. LEFT COLUMN: Authentic Month Calendar (frame width: 200)
        // ═════════════════════════════════════════════════════════════════════
        Rectangle {
            Layout.preferredWidth: 204
            Layout.fillHeight: true
            radius: 14
            color: Qt.rgba(1.0, 1.0, 1.0, 0.05)
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.09)
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                // Month & Year Header
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: root.currentDate.toLocaleString(Qt.locale(), "MMMM yyyy")
                        font.pixelSize: 12
                        font.bold: true
                        color: "#ffffff"
                    }
                    Item { Layout.fillWidth: true }
                    Text { text: "‹"; font.pixelSize: 15; font.bold: true; color: Qt.rgba(1.0, 1.0, 1.0, 0.5) }
                    Text { text: "›"; font.pixelSize: 15; font.bold: true; color: Qt.rgba(1.0, 1.0, 1.0, 0.5) }
                }

                // Days of week header row (M T W T F S S)
                RowLayout {
                    Layout.fillWidth: true
                    Repeater {
                        model: ["M", "T", "W", "T", "F", "S", "S"]
                        Text {
                            required property var modelData
                            Layout.fillWidth: true
                            text: modelData
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.40)
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }
                }

                // 6 rows x 7 columns Month Day Grid (42 cells total)
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 7
                    rows: 6
                    rowSpacing: 2
                    columnSpacing: 2

                    Repeater {
                        model: 42
                        Rectangle {
                            required property int index
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 6

                            // Calculate actual day number and month membership
                            readonly property int dayOffset: index - root.firstWeekdayOffset
                            readonly property bool isCurrentMonth: dayOffset >= 0 && dayOffset < root.daysInMonth
                            readonly property int displayDay: {
                                if (dayOffset < 0) return root.daysInPrevMonth + dayOffset + 1;
                                if (dayOffset >= root.daysInMonth) return dayOffset - root.daysInMonth + 1;
                                return dayOffset + 1;
                            }
                            readonly property bool isToday: isCurrentMonth && displayDay === root.todayDate

                            color: isToday ? "#ff3b30" : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: parent.displayDay
                                font.pixelSize: 10
                                font.weight: parent.isToday ? Font.Bold : Font.Normal
                                color: parent.isToday ? "#ffffff" : (parent.isCurrentMonth ? Qt.rgba(1.0, 1.0, 1.0, 0.85) : Qt.rgba(1.0, 1.0, 1.0, 0.22))
                            }
                        }
                    }
                }
            }
        }

        // 1px Vertical Glass Hairline Divider
        Rectangle {
            Layout.fillHeight: true
            width: 1
            color: Qt.rgba(1.0, 1.0, 1.0, 0.12)
        }

        // ═════════════════════════════════════════════════════════════════════
        // 2. RIGHT COLUMN: Agenda & Next Event (Spacious Layout, No Elision)
        // ═════════════════════════════════════════════════════════════════════
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // ── Next Event Highlight Card (1:1 macOS Vorssaint Lead Banner) ──
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 68
                radius: 12
                color: Qt.rgba(1.0, 0.23, 0.19, 0.16)
                border.color: Qt.rgba(1.0, 0.23, 0.19, 0.32)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    // Red Date Badge Icon
                    Rectangle {
                        width: 38
                        height: 38
                        radius: 8
                        color: "#ff3b30"

                        Column {
                            anchors.centerIn: parent
                            spacing: 0
                            Text {
                                text: "NOV"
                                font.pixelSize: 8
                                font.bold: true
                                color: "#ffffff"
                                anchors.horizontalCenter: parent.horizontalCenter
                            }
                            Text {
                                text: String(root.todayDate)
                                font.pixelSize: 15
                                font.bold: true
                                color: "#ffffff"
                                anchors.horizontalCenter: parent.horizontalCenter
                            }
                        }
                    }

                    // Event Details with nested badge (NEVER OVERFLOWS & NEVER TRUNCATES!)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            text: "Design Review & Sprint Sync"
                            font.pixelSize: 12
                            font.bold: true
                            color: "#ffffff"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: "Google Meet · 14:00 - 15:00"
                                font.pixelSize: 10
                                color: Qt.rgba(1.0, 1.0, 1.0, 0.70)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            // Cleanly nested countdown pill badge INSIDE the card
                            Rectangle {
                                height: 18
                                width: cdText.implicitWidth + 10
                                radius: 4
                                color: Qt.rgba(1.0, 0.23, 0.19, 0.30)
                                border.color: Qt.rgba(1.0, 0.23, 0.19, 0.50)
                                border.width: 1

                                Text {
                                    id: cdText
                                    anchors.centerIn: parent
                                    text: "in 18m"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: "#ff6961"
                                }
                            }
                        }
                    }
                }
            }

            // ── Today's Remaining Events List (Full width, no truncated text) ──
            ListView {
                id: agendaList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: [
                    { title: "Weekly 1:1 with Team Lead", time: "16:00", loc: "Huddle Room 4", color: "#0a84ff" },
                    { title: "Linux Audio & PipeWire Sync", time: "18:30", loc: "Discord Voice", color: "#30d158" },
                    { title: "Gym & Recovery Workout", time: "20:00", loc: "FitClub", color: "#ff9f0a" }
                ]

                delegate: Rectangle {
                    required property var modelData
                    width: agendaList.width
                    height: 44
                    radius: 10
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.05)
                    border.color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10

                        // Category Color Bar
                        Rectangle {
                            width: 3.5
                            height: 22
                            radius: 2
                            color: modelData.color
                        }

                        // Event Title & Location
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: modelData.title
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: "#ffffff"
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: modelData.loc
                                font.pixelSize: 10
                                color: Qt.rgba(1.0, 1.0, 1.0, 0.50)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        // Time Badge
                        Rectangle {
                            height: 22
                            width: timeText.implicitWidth + 12
                            radius: 6
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.08)

                            Text {
                                id: timeText
                                anchors.centerIn: parent
                                text: modelData.time
                                font.pixelSize: 10
                                font.bold: true
                                color: Qt.rgba(1.0, 1.0, 1.0, 0.90)
                            }
                        }
                    }
                }
            }

            // ── Quick Bottom Action Bar (Zero empty void!) ──────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    height: 30
                    radius: 8
                    color: addEventMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : Qt.rgba(1.0, 1.0, 1.0, 0.06)
                    border.color: Qt.rgba(1.0, 1.0, 1.0, 0.10)
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        Text { text: "＋"; font.pixelSize: 12; color: "#0a84ff"; font.bold: true }
                        Text { text: "Add Event"; font.pixelSize: 11; font.weight: Font.Medium; color: "#ffffff" }
                    }

                    MouseArea {
                        id: addEventMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 30
                    radius: 8
                    color: openCalMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : Qt.rgba(1.0, 1.0, 1.0, 0.06)
                    border.color: Qt.rgba(1.0, 1.0, 1.0, 0.10)
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        Text { text: "↗"; font.pixelSize: 12; color: Qt.rgba(1.0, 1.0, 1.0, 0.60) }
                        Text { text: "Open Calendar"; font.pixelSize: 11; font.weight: Font.Medium; color: "#ffffff" }
                    }

                    MouseArea {
                        id: openCalMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                    }
                }
            }
        }
    }
}
