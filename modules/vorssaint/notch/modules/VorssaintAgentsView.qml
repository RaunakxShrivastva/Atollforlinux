import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root

    implicitHeight: 320
    implicitWidth: parent.width

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 14

        // Period Selector Header (Today / Week / Month)
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "AI Telemetry & Quota"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: "#ffffff"
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                width: 140
                height: 24
                radius: 12
                color: Qt.rgba(1.000, 1.000, 1.000, 0.080)
                RowLayout {
                    anchors.centerIn: parent
                    spacing: 8
                    Text { text: "Today"; font.pixelSize: 10; font.bold: true; color: "#ffffff" }
                    Text { text: "Week"; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.450) }
                    Text { text: "Month"; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.450) }
                }
            }
        }

        // Active Session Card
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 64
            radius: 12
            color: Qt.rgba(0.420, 0.275, 0.757, 0.200)
            border.color: Qt.rgba(0.659, 0.333, 0.969, 0.400)
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                Rectangle {
                    width: 36
                    height: 36
                    radius: 18
                    color: "#a855f7"
                    Text {
                        anchors.centerIn: parent
                        text: "✦"
                        font.pixelSize: 18
                        color: "#ffffff"
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: "Claude 3.7 Sonnet (Thinking)"
                        font.pixelSize: 12
                        font.bold: true
                        color: "#ffffff"
                    }
                    Text {
                        text: "Porting Vorssaint Dynamic Island architecture to QML"
                        font.pixelSize: 11
                        color: Qt.rgba(1.000, 1.000, 1.000, 0.700)
                        elide: Text.ElideRight
                        Layout.maximumWidth: 320
                    }
                }

                Text {
                    text: "02:14"
                    font.pixelSize: 12
                    font.bold: true
                    color: "#c084fc"
                }
            }
        }

        // Provider Telemetry Cards Grid
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 10
            columnSpacing: 10

            // Claude Quota Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 74
                radius: 12
                color: Qt.rgba(1.000, 1.000, 1.000, 0.060)
                border.color: Qt.rgba(1.000, 1.000, 1.000, 0.080)
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Claude"; font.pixelSize: 11; font.bold: true; color: "#ffffff" }
                        Item { Layout.fillWidth: true }
                        Text { text: "Resets in 3h"; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.400) }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Qt.rgba(1.000, 1.000, 1.000, 0.150)
                        Rectangle {
                            width: parent.width * 0.68
                            height: parent.height
                            radius: 2
                            color: "#a855f7"
                        }
                    }
                    Text { text: "68% used • 42,100 tokens"; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.650) }
                }
            }

            // GitHub Copilot Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 74
                radius: 12
                color: Qt.rgba(1.000, 1.000, 1.000, 0.060)
                border.color: Qt.rgba(1.000, 1.000, 1.000, 0.080)
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Copilot"; font.pixelSize: 11; font.bold: true; color: "#ffffff" }
                        Item { Layout.fillWidth: true }
                        Text { text: "Unlimited"; font.pixelSize: 10; color: "#30d158" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Qt.rgba(1.000, 1.000, 1.000, 0.150)
                        Rectangle {
                            width: parent.width * 0.25
                            height: parent.height
                            radius: 2
                            color: "#30d158"
                        }
                    }
                    Text { text: "320 completions today"; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.650) }
                }
            }

            // Codex / OpenAI Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 74
                radius: 12
                color: Qt.rgba(1.000, 1.000, 1.000, 0.060)
                border.color: Qt.rgba(1.000, 1.000, 1.000, 0.080)
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "OpenAI Codex"; font.pixelSize: 11; font.bold: true; color: "#ffffff" }
                        Item { Layout.fillWidth: true }
                        Text { text: "$1.42 spent"; font.pixelSize: 10; color: "#ff9f0a" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Qt.rgba(1.000, 1.000, 1.000, 0.150)
                        Rectangle {
                            width: parent.width * 0.42
                            height: parent.height
                            radius: 2
                            color: "#ff9f0a"
                        }
                    }
                    Text { text: "$50.00 monthly soft cap"; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.650) }
                }
            }

            // Cursor Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 74
                radius: 12
                color: Qt.rgba(1.000, 1.000, 1.000, 0.060)
                border.color: Qt.rgba(1.000, 1.000, 1.000, 0.080)
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Cursor Pro"; font.pixelSize: 11; font.bold: true; color: "#ffffff" }
                        Item { Layout.fillWidth: true }
                        Text { text: "410 / 500 Fast"; font.pixelSize: 10; color: "#0a84ff" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Qt.rgba(1.000, 1.000, 1.000, 0.150)
                        Rectangle {
                            width: parent.width * 0.82
                            height: parent.height
                            radius: 2
                            color: "#0a84ff"
                        }
                    }
                    Text { text: "Fast requests pool"; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.650) }
                }
            }
        }
    }
}
