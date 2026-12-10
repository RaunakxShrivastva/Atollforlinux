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

        Text { text: "Camera Live Mirror"; font.pixelSize: 13; font.bold: true; color: "#ffffff" }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: "#000000"
            border.color: Qt.rgba(1.000, 1.000, 1.000, 0.150)
            border.width: 1

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8
                Text { text: "📹"; font.pixelSize: 32; Layout.alignment: Qt.AlignHCenter }
                Text { text: "Click to start webcam preview"; font.pixelSize: 11; color: Qt.rgba(1.000, 1.000, 1.000, 0.500); Layout.alignment: Qt.AlignHCenter }
            }
        }
    }
}
