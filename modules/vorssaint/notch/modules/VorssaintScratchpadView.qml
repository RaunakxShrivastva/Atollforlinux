import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root
    implicitHeight: 280
    implicitWidth: parent.width

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Text { text: "Quick Scratchpad Note"; font.pixelSize: 13; font.bold: true; color: "#ffffff" }
            Item { Layout.fillWidth: true }
            Text { text: "Autosaved"; font.pixelSize: 10; color: "#30d158" }
        }

        TextArea {
            Layout.fillWidth: true
            Layout.fillHeight: true
            placeholderText: "Type thoughts, links, code snippets..."
            color: "#ffffff"
            font.pixelSize: 12
            background: Rectangle {
                radius: 10
                color: Qt.rgba(1.000, 1.000, 1.000, 0.060)
                border.color: Qt.rgba(1.000, 1.000, 1.000, 0.100)
                border.width: 1
            }
        }
    }
}
