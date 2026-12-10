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

        Text { text: "Active Downloads"; font.pixelSize: 13; font.bold: true; color: "#ffffff" }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: [
                { name: "ubuntu-24.04.1-desktop-amd64.iso", percent: 0.72, speed: "12.4 MB/s" },
                { name: "blender-4.3.0-linux-x64.tar.xz", percent: 0.35, speed: "8.1 MB/s" }
            ]

            delegate: Rectangle {
                required property var modelData
                width: parent.width
                height: 56
                radius: 10
                color: Qt.rgba(1.000, 1.000, 1.000, 0.060)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: parent.parent.parent.modelData.name; font.pixelSize: 11; font.bold: true; color: "#ffffff"; elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: parent.parent.parent.modelData.speed; font.pixelSize: 10; color: Qt.rgba(1.000, 1.000, 1.000, 0.500) }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Qt.rgba(1.000, 1.000, 1.000, 0.100)
                        Rectangle { width: parent.width * parent.parent.parent.modelData.percent; height: 4; radius: 2; color: "#0a84ff" }
                    }
                }
            }
        }
    }
}
