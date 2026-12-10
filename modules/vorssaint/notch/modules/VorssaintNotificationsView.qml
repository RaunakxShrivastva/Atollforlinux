import QtQuick
import QtQuick.Layouts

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
            Text { text: "Notifications Center"; font.pixelSize: 13; font.bold: true; color: "#ffffff" }
            Item { Layout.fillWidth: true }
            Text { text: "Clear All"; font.pixelSize: 11; color: "#0a84ff" }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: [
                { app: "Slack", title: "Elena", body: "Checked the new island branch!", time: "4m ago" },
                { app: "GitHub", title: "Pull Request #42", body: "Merged into main by vorssaint", time: "18m ago" }
            ]

            delegate: Rectangle {
                required property var modelData
                width: parent.width
                height: 52
                radius: 10
                color: Qt.rgba(1.000, 1.000, 1.000, 0.060)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: parent.parent.parent.modelData.app; font.pixelSize: 10; font.bold: true; color: "#0a84ff" }
                        Item { Layout.fillWidth: true }
                        Text { text: parent.parent.parent.modelData.time; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.400) }
                    }
                    Text { text: parent.parent.parent.modelData.title + ": " + parent.parent.parent.modelData.body; font.pixelSize: 11; color: "#ffffff"; elide: Text.ElideRight; Layout.fillWidth: true }
                }
            }
        }
    }
}
