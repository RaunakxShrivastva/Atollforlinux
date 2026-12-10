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

        Text { text: "Screen Region Watcher"; font.pixelSize: 13; font.bold: true; color: "#ffffff" }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: Qt.rgba(1.000, 1.000, 1.000, 0.040)
            border.color: Qt.rgba(1.000, 1.000, 1.000, 0.100)
            border.width: 1

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8
                Text { text: "👁"; font.pixelSize: 28; Layout.alignment: Qt.AlignHCenter }
                Text { text: "Select a screen region to monitor for pixel changes"; font.pixelSize: 11; color: Qt.rgba(1.000, 1.000, 1.000, 0.600); Layout.alignment: Qt.AlignHCenter }
            }
        }
    }
}
