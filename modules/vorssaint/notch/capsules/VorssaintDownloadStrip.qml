import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property int percent: 65
    property string fileName: "archlinux.iso"

    implicitHeight: 28
    implicitWidth: dlRow.implicitWidth + 20

    RowLayout {
        id: dlRow
        anchors.centerIn: parent
        spacing: 8

        Rectangle {
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
            radius: 9
            color: "#0a84ff"

            Text {
                anchors.centerIn: parent
                text: "↓"
                color: "#ffffff"
                font.pixelSize: 11
                font.bold: true
            }
        }

        Text {
            Layout.maximumWidth: 100
            text: root.fileName
            color: "#ffffff"
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Text {
            text: root.percent + "%"
            color: "#0a84ff"
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }
    }
}
