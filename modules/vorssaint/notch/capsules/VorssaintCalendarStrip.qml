import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property string eventTitle: "Team Sync"
    property string timeLeft: "in 12m"

    implicitHeight: 28
    implicitWidth: calRow.implicitWidth + 20

    RowLayout {
        id: calRow
        anchors.centerIn: parent
        spacing: 8

        Rectangle {
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
            radius: 4
            color: "#ff3b30"

            Text {
                anchors.centerIn: parent
                text: new Date().getDate()
                color: "#ffffff"
                font.pixelSize: 10
                font.bold: true
            }
        }

        Text {
            Layout.maximumWidth: 110
            text: root.eventTitle
            color: "#ffffff"
            font.pixelSize: 11
            font.weight: Font.Medium
            elide: Text.ElideRight
        }

        Text {
            text: root.timeLeft
            color: "#ff3b30"
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }
    }
}
