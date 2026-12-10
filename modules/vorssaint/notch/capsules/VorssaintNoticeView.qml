import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property string iconSymbol: "speaker.wave.3.fill"
    property string titleText: "Volume"
    property real level: 0.75 // 0.0 - 1.0

    implicitHeight: 28
    implicitWidth: noticeRow.implicitWidth + 22

    RowLayout {
        id: noticeRow
        anchors.centerIn: parent
        spacing: 8

        Text {
            text: "🔊"
            font.pixelSize: 12
            color: "#ffffff"
        }

        Rectangle {
            Layout.preferredWidth: 70
            Layout.preferredHeight: 5
            radius: 2.5
            color: Qt.rgba(1.000, 1.000, 1.000, 0.200)

            Rectangle {
                width: parent.width * Math.min(1.0, Math.max(0.0, root.level))
                height: parent.height
                radius: parent.radius
                color: "#ffffff"
            }
        }

        Text {
            text: Math.round(root.level * 100) + "%"
            color: Qt.rgba(1.000, 1.000, 1.000, 0.850)
            font.pixelSize: 11
            font.bold: true
        }
    }
}
