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

        // 4 Key Metrics Cards (CPU, RAM, GPU, Battery)
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 10
            columnSpacing: 10

            // CPU Gauge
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
                        Text { text: "CPU Load"; font.pixelSize: 11; font.bold: true; color: "#ffffff" }
                        Item { Layout.fillWidth: true }
                        Text { text: "28%"; font.pixelSize: 11; font.bold: true; color: "#30d158" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Qt.rgba(1.000, 1.000, 1.000, 0.150)
                        Rectangle { width: parent.width * 0.28; height: parent.height; radius: 2; color: "#30d158" }
                    }
                    Text { text: "12 Cores • 48°C"; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.600) }
                }
            }

            // RAM Pressure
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
                        Text { text: "Memory Pressure"; font.pixelSize: 11; font.bold: true; color: "#ffffff" }
                        Item { Layout.fillWidth: true }
                        Text { text: "54%"; font.pixelSize: 11; font.bold: true; color: "#ff9f0a" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Qt.rgba(1.000, 1.000, 1.000, 0.150)
                        Rectangle { width: parent.width * 0.54; height: parent.height; radius: 2; color: "#ff9f0a" }
                    }
                    Text { text: "8.6 GB of 16 GB used"; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.600) }
                }
            }

            // GPU Card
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
                        Text { text: "GPU Engine"; font.pixelSize: 11; font.bold: true; color: "#ffffff" }
                        Item { Layout.fillWidth: true }
                        Text { text: "14%"; font.pixelSize: 11; font.bold: true; color: "#0a84ff" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Qt.rgba(1.000, 1.000, 1.000, 0.150)
                        Rectangle { width: parent.width * 0.14; height: parent.height; radius: 2; color: "#0a84ff" }
                    }
                    Text { text: "VRAM: 1.2 / 8 GB"; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.600) }
                }
            }

            // Battery / Power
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
                        Text { text: "Power & Battery"; font.pixelSize: 11; font.bold: true; color: "#ffffff" }
                        Item { Layout.fillWidth: true }
                        Text { text: "88% ⚡"; font.pixelSize: 11; font.bold: true; color: "#30d158" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Qt.rgba(1.000, 1.000, 1.000, 0.150)
                        Rectangle { width: parent.width * 0.88; height: parent.height; radius: 2; color: "#30d158" }
                    }
                    Text { text: "Discharging • 4h 15m left"; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.600) }
                }
            }
        }

        // Top Resource Processes
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "Top Energy Consumers"
                font.pixelSize: 11
                font.bold: true
                color: Qt.rgba(1.000, 1.000, 1.000, 0.700)
            }

            Repeater {
                model: [
                    { name: "quickshell", cpu: "8.4%", mem: "240 MB" },
                    { name: "chrome", cpu: "6.1%", mem: "1.4 GB" },
                    { name: "code", cpu: "4.2%", mem: "680 MB" }
                ]

                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Text { text: modelData.name; font.pixelSize: 11; color: "#ffffff"; Layout.preferredWidth: 120 }
                    Item { Layout.fillWidth: true }
                    Text { text: modelData.cpu; font.pixelSize: 11; color: "#30d158"; Layout.preferredWidth: 60 }
                    Text { text: modelData.mem; font.pixelSize: 11; color: Qt.rgba(1.000, 1.000, 1.000, 0.500); Layout.preferredWidth: 60 }
                }
            }
        }
    }
}
