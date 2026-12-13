import QtQuick

Item {
    id: root
    anchors.fill: parent

    // Driven by glanceBackend.isLowLight && faceIdMode
    property bool active: false

    // Warm white (~4500K) matching Glance EdgeLightController.swift
    readonly property color glowCore: Qt.rgba(1.0, 0.91, 0.80, 0.92)
    readonly property color glowMid: Qt.rgba(1.0, 0.87, 0.72, 0.42)
    readonly property color glowFade: Qt.rgba(1.0, 0.85, 0.68, 0.0)
    readonly property real bandWidth: 110

    opacity: active ? 1.0 : 0.0
    visible: opacity > 0.001

    Behavior on opacity {
        NumberAnimation {
            duration: root.active ? 350 : 220
            easing.type: Easing.OutCubic
        }
    }

    // Top edge glow
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.bandWidth
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.glowCore }
            GradientStop { position: 0.38; color: root.glowMid }
            GradientStop { position: 1.0; color: root.glowFade }
        }
    }

    // Bottom edge glow
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.bandWidth
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.glowFade }
            GradientStop { position: 0.62; color: root.glowMid }
            GradientStop { position: 1.0; color: root.glowCore }
        }
    }

    // Left edge glow
    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.bandWidth
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: root.glowCore }
            GradientStop { position: 0.38; color: root.glowMid }
            GradientStop { position: 1.0; color: root.glowFade }
        }
    }

    // Right edge glow
    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.bandWidth
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: root.glowFade }
            GradientStop { position: 0.62; color: root.glowMid }
            GradientStop { position: 1.0; color: root.glowCore }
        }
    }
}
