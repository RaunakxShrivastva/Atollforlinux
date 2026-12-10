import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property string agentName: "Claude"
    property string statusText: "Thinking..."
    property bool active: true
    property string elapsed: "01:24"

    implicitHeight: 28
    implicitWidth: agentRow.implicitWidth + 20

    RowLayout {
        id: agentRow
        anchors.centerIn: parent
        spacing: 8

        // Left Wing: Animated AI Sparkle with Breathing Glow
        Rectangle {
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
            radius: 10
            color: "#6b46c1"
            opacity: pulseGlow.glowOpacity

            Text {
                anchors.centerIn: parent
                text: "✦"
                font.pixelSize: 12
                color: "#ffffff"
            }
        }

        Item {
            id: pulseGlow
            property real glowOpacity: 0.8
            SequentialAnimation on glowOpacity {
                running: root.active
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutQuad }
                NumberAnimation { to: 0.55; duration: 600; easing.type: Easing.InOutQuad }
            }
        }

        // Title / Status
        Text {
            Layout.maximumWidth: 120
            text: root.agentName + ": " + root.statusText
            color: "#d8b4fe"
            font.pixelSize: 11
            font.weight: Font.Medium
            elide: Text.ElideRight
        }

        // Right Wing: Elapsed Time
        Text {
            text: root.elapsed
            color: "#a855f7"
            font.pixelSize: 11
            font.bold: true
        }
    }
}
