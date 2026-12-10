import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root
    implicitHeight: 300
    implicitWidth: parent.width

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        TextField {
            Layout.fillWidth: true
            placeholderText: "Search clipboard history..."
            color: "#ffffff"
            background: Rectangle {
                radius: 8
                color: Qt.rgba(1.000, 1.000, 1.000, 0.080)
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: [
                { type: "text", text: "git checkout -b feature/vorssaint-notch", time: "2m ago" },
                { type: "color", text: "#0a84ff (Apple System Blue)", time: "14m ago" },
                { type: "text", text: "https://github.com/vorssaint/vorssaint-utils", time: "1h ago" }
            ]

            delegate: Rectangle {
                required property var modelData
                width: parent.width
                height: 44
                radius: 10
                color: Qt.rgba(1.000, 1.000, 1.000, 0.060)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    Text { text: parent.parent.modelData.type === "color" ? "🎨" : "📋"; font.pixelSize: 12 }
                    Text {
                        Layout.fillWidth: true
                        text: parent.parent.modelData.text
                        font.pixelSize: 11
                        color: "#ffffff"
                        elide: Text.ElideRight
                    }
                    Text { text: parent.parent.modelData.time; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.400) }
                }
            }
        }
    }
}
