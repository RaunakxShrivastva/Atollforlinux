import QtQuick
import "../../../../services"

Item {
    id: root

    property string mascotStyle: Settings.vorssaintMascotStyle // "minimal", "robot"
    property string mascotShape: Settings.vorssaintMascotShape // "ball", "egg", "squircle", "pill"
    property string palette: Settings.vorssaintMascotPalette // "pearl", "matcha", "lavender", "sunset"
    property bool isPlaying: MPRISService.playbackState === "Playing"

    implicitWidth: 26
    implicitHeight: 26

    // Palette mapping
    readonly property color bodyColor: {
        switch (palette) {
            case "matcha": return "#a3d9a5";
            case "lavender": return "#c8b6ff";
            case "sunset": return "#ffb38a";
            case "sky": return "#90e0ef";
            case "butter": return "#ffeaa7";
            case "pearl":
            default: return "#f2f2f7";
        }
    }

    // Companion bounce animation when music plays
    property real bobOffset: 0.0

    SequentialAnimation on bobOffset {
        running: root.isPlaying && Settings.vorssaintMascotEnabled
        loops: Animation.Infinite
        NumberAnimation { to: -2.5; duration: 240; easing.type: Easing.OutQuad }
        NumberAnimation { to: 0; duration: 240; easing.type: Easing.InQuad }
    }

    // Mascot Body
    Rectangle {
        id: mascotBody
        width: 22
        height: 22
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.bobOffset

        color: root.mascotStyle === "robot" ? "#2c2c2e" : root.bodyColor
        border.color: root.mascotStyle === "robot" ? "#0a84ff" : "transparent"
        border.width: root.mascotStyle === "robot" ? 1.2 : 0

        radius: {
            if (root.mascotShape === "ball") return width / 2;
            if (root.mascotShape === "egg") return width * 0.45;
            if (root.mascotShape === "pill") return width / 2;
            return 7; // squircle
        }

        // Specular highlight on top
        Rectangle {
            width: parent.width * 0.6
            height: 3
            anchors.top: parent.top
            anchors.topMargin: 2
            anchors.horizontalCenter: parent.horizontalCenter
            radius: 1.5
            color: "#ffffff"
            opacity: 0.35
        }

        // Eyes container
        Item {
            id: eyesContainer
            width: 14
            height: 6
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 0.5

            // Left Eye
            Rectangle {
                id: leftEye
                width: 2.8
                height: root.eyeHeight
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                radius: 1.4
                color: root.mascotStyle === "robot" ? "#30d158" : "#121214"
            }

            // Right Eye
            Rectangle {
                id: rightEye
                width: 2.8
                height: root.eyeHeight
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                radius: 1.4
                color: root.mascotStyle === "robot" ? "#30d158" : "#121214"
            }
        }
    }

    // Blink physics
    property real eyeHeight: 3.2

    Timer {
        id: blinkTrigger
        interval: Math.floor(Math.random() * 2500) + 2000
        running: true
        repeat: true
        onTriggered: {
            blinkAnim.restart();
            interval = Math.floor(Math.random() * 3000) + 1500;
        }
    }

    SequentialAnimation {
        id: blinkAnim
        NumberAnimation { target: root; property: "eyeHeight"; to: 0.4; duration: 75; easing.type: Easing.InQuad }
        NumberAnimation { target: root; property: "eyeHeight"; to: 3.2; duration: 90; easing.type: Easing.OutQuad }
    }
}
