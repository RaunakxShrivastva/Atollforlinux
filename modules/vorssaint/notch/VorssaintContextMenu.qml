import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Popup {
    id: root

    property bool pinned: false
    signal pinToggled()
    signal settingsRequested()
    signal collapseRequested()

    padding: 6
    width: 180

    background: Rectangle {
        radius: 12
        color: Qt.rgba(0.12, 0.12, 0.14, 0.96)
        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.18)
        border.width: 1

        // Ambient drop shadow
        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: parent.radius + 4
            color: "transparent"
            border.color: Qt.rgba(0.0, 0.0, 0.0, 0.35)
            border.width: 4
            z: -1
        }
    }

    contentItem: ColumnLayout {
        spacing: 2

        // Pin Item
        Rectangle {
            Layout.fillWidth: true
            height: 28
            radius: 6
            color: pinMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8
                Text { text: root.pinned ? "📌" : "📍"; font.pixelSize: 11 }
                Text {
                    text: root.pinned ? "Unpin Island" : "Pin Island"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: "#ffffff"
                    Layout.fillWidth: true
                }
            }

            MouseArea {
                id: pinMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.close();
                    root.pinToggled();
                }
            }
        }

        // Settings Item
        Rectangle {
            Layout.fillWidth: true
            height: 28
            radius: 6
            color: setMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8
                Text { text: "⚙"; font.pixelSize: 11; color: "#ffffff" }
                Text {
                    text: "Island Settings..."
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: "#ffffff"
                    Layout.fillWidth: true
                }
                Text {
                    text: "⌘,"
                    font.pixelSize: 10
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.4)
                }
            }

            MouseArea {
                id: setMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.close();
                    root.settingsRequested();
                }
            }
        }

        // Separator
        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Qt.rgba(1.0, 1.0, 1.0, 0.1)
            Layout.topMargin: 2
            Layout.bottomMargin: 2
        }

        // Collapse Item
        Rectangle {
            Layout.fillWidth: true
            height: 28
            radius: 6
            color: colMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8
                Text { text: "▲"; font.pixelSize: 10; color: "#ffffff" }
                Text {
                    text: "Collapse Island"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: "#ffffff"
                    Layout.fillWidth: true
                }
                Text {
                    text: "Esc"
                    font.pixelSize: 10
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.4)
                }
            }

            MouseArea {
                id: colMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.close();
                    root.collapseRequested();
                }
            }
        }
    }
}
