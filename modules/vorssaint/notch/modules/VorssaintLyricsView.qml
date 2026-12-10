import QtQuick
import QtQuick.Layouts
import "../../../../services"

Item {
    id: root

    implicitHeight: 220
    implicitWidth: parent.width

    ListView {
        id: lyricsList
        anchors.fill: parent
        anchors.margins: 12
        clip: true
        spacing: 14

        model: [
            { text: "Take a breath, take it deep", active: false },
            { text: "Calm yourself, he says to me", active: false },
            { text: "If you play it right, you can win it all", active: true },
            { text: "Stand tall until the shadows fall", active: false },
            { text: "Golden light across the dawn", active: false }
        ]

        delegate: Item {
            required property var modelData
            width: lyricsList.width
            height: lyricText.implicitHeight + 4

            Text {
                id: lyricText
                anchors.centerIn: parent
                text: parent.modelData.text
                font.pixelSize: parent.modelData.active ? 15 : 13
                font.weight: parent.modelData.active ? Font.Bold : Font.Normal
                color: parent.modelData.active ? "#ffffff" : Qt.rgba(1.000, 1.000, 1.000, 0.400)
                scale: parent.modelData.active ? 1.05 : 1.0
                Behavior on scale { NumberAnimation { duration: 200 } }
                Behavior on color { ColorAnimation { duration: 200 } }
            }
        }
    }
}
