import QtQuick
import QtQuick.Layouts

Item {
    id: root
    implicitHeight: 260
    implicitWidth: parent.width

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        Text { text: "Quick Tools & Actions"; font.pixelSize: 13; font.bold: true; color: "#ffffff" }

        GridLayout {
            Layout.fillWidth: true
            columns: 3
            rowSpacing: 10
            columnSpacing: 10

            Repeater {
                model: [
                    { name: "Terminal", icon: "💻" },
                    { name: "Calculator", icon: "🧮" },
                    { name: "Color Picker", icon: "🎨" },
                    { name: "Task Manager", icon: "📊" },
                    { name: "Sleep Display", icon: "💤" },
                    { name: "Restart Bar", icon: "🔄" }
                ]

                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52
                    radius: 10
                    color: Qt.rgba(1.000, 1.000, 1.000, 0.080)

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        Text { text: parent.parent.modelData.icon; font.pixelSize: 16 }
                        Text { text: parent.parent.modelData.name; font.pixelSize: 11; font.weight: Font.Medium; color: "#ffffff" }
                    }
                }
            }
        }
    }
}
