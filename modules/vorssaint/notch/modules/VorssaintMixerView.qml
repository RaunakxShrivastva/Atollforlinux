import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../../services"

Item {
    id: root

    implicitHeight: 340
    implicitWidth: parent.width

    readonly property real masterVol: {
        if (typeof AudioService !== "undefined" && AudioService.volume !== undefined && !isNaN(AudioService.volume)) {
            return Math.max(0, Math.min(1.0, AudioService.volume));
        }
        return 0.80;
    }
    readonly property bool isMasterMuted: Boolean(typeof AudioService !== "undefined" && AudioService.muted)

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        // ═════════════════════════════════════════════════════════════════════
        // 1. LEFT DESK: Master Output Fader (1:1 port of NotchMasterFader.swift)
        // ═════════════════════════════════════════════════════════════════════
        Rectangle {
            Layout.preferredWidth: 96
            Layout.fillHeight: true
            radius: 14
            color: Qt.rgba(1.0, 1.0, 1.0, 0.05)
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.10)
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                // Mute / Speaker Icon Button (32x32 circle)
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 32
                    height: 32
                    radius: 16
                    color: masterMuteArea.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.20) : Qt.rgba(1.0, 1.0, 1.0, 0.08)
                    border.color: Qt.rgba(1.0, 1.0, 1.0, 0.14)
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: (root.isMasterMuted || root.masterVol <= 0.01) ? "🔇" : "🔊"
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: masterMuteArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (typeof AudioService.toggleMute === "function") {
                                AudioService.toggleMute();
                            }
                        }
                    }
                }

                Text {
                    text: "Master"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: "#ffffff"
                    Layout.alignment: Qt.AlignHCenter
                }

                // Authentic macOS 32px Wide Thick Vertical Pill Track
                Item {
                    id: masterFaderTrack
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillHeight: true
                    Layout.preferredWidth: 32
                    Layout.minimumHeight: 140

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.10)
                        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.16)
                        border.width: 1
                        clip: true

                        // Active Volume Fill from Bottom
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: Math.max(0, Math.min(parent.height, parent.height * root.masterVol))
                            radius: 16
                            color: root.isMasterMuted ? Qt.rgba(1.0, 0.23, 0.19, 0.85) : "#0a84ff"

                            Behavior on height {
                                enabled: !masterDragMouse.pressed
                                NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                            }
                        }

                        // Top Specular Highlight Line
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.25)
                        }
                    }

                    // Level Slider Mouse Interaction (Drag & Scroll Wheel)
                    MouseArea {
                        id: masterDragMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        function updateFromMouse(mouseY) {
                            var frac = 1.0 - Math.max(0, Math.min(1.0, mouseY / height));
                            AudioService.setVolume(frac);
                        }

                        onPressed: (mouse) => updateFromMouse(mouse.y)
                        onPositionChanged: (mouse) => {
                            if (pressed) updateFromMouse(mouse.y);
                        }
                        onWheel: (wheel) => {
                            var delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                            AudioService.setVolume(Math.max(0, Math.min(1.0, root.masterVol + delta)));
                        }
                    }
                }

                // Percentage Badge (Guaranteed integer, NEVER NaN)
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    height: 22
                    width: masterPercentText.implicitWidth + 14
                    radius: 6
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.08)

                    Text {
                        id: masterPercentText
                        anchors.centerIn: parent
                        text: Math.round(root.masterVol * 100) + "%"
                        font.pixelSize: 11
                        font.bold: true
                        color: root.isMasterMuted ? "#ff453a" : "#ffffff"
                    }
                }
            }
        }

        // 1px Vertical Glass Hairline Divider
        Rectangle {
            Layout.fillHeight: true
            width: 1
            color: Qt.rgba(1.0, 1.0, 1.0, 0.12)
        }

        // ═════════════════════════════════════════════════════════════════════
        // 2. RIGHT DESK: Per-App Volume Faders (1:1 port of NotchAppFader.swift)
        // ═════════════════════════════════════════════════════════════════════
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Flickable {
                id: appsFlickable
                anchors.fill: parent
                clip: true
                contentWidth: appsRow.implicitWidth
                contentHeight: height
                flickableDirection: Flickable.HorizontalFlick

                Row {
                    id: appsRow
                    height: appsFlickable.height
                    spacing: 12

                    Repeater {
                        model: [
                            { id: "browser", name: "Browser", icon: "🌐", tint: "#30d158", defaultVol: 0.85 },
                            { id: "music", name: "Music", icon: "♫", tint: "#ff375f", defaultVol: 0.70 },
                            { id: "discord", name: "Discord", icon: "💬", tint: "#5865f2", defaultVol: 0.60 },
                            { id: "terminal", name: "Terminal", icon: "📟", tint: "#ffd60a", defaultVol: 0.90 },
                            { id: "system", name: "Alerts", icon: "🔔", tint: "#bf5af2", defaultVol: 0.75 }
                        ]

                        delegate: Rectangle {
                            id: appCard
                            required property var modelData
                            height: appsRow.height
                            width: 86
                            radius: 12
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.04)
                            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
                            border.width: 1

                            property real appVol: modelData.defaultVol
                            property bool isAppMuted: appVol <= 0.01

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 8

                                // App Icon (Rounded 30x30 squircle)
                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: 30
                                    height: 30
                                    radius: 8
                                    color: Qt.rgba(1.0, 1.0, 1.0, 0.09)

                                    Text {
                                        anchors.centerIn: parent
                                        text: appCard.modelData.icon || "🔊"
                                        font.pixelSize: 15
                                    }
                                }

                                // App Name (Positioned BELOW the icon with zero overlap!)
                                Text {
                                    text: appCard.modelData.name || "App"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: "#ffffff"
                                    elide: Text.ElideRight
                                    Layout.maximumWidth: 70
                                    Layout.alignment: Qt.AlignHCenter
                                }

                                // Authentic 30px Wide Vertical Pill Slider for App
                                Item {
                                    id: appFaderTrack
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.fillHeight: true
                                    Layout.preferredWidth: 30
                                    Layout.minimumHeight: 140

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 15
                                        color: Qt.rgba(1.0, 1.0, 1.0, 0.10)
                                        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.15)
                                        border.width: 1
                                        clip: true

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: Math.max(0, Math.min(parent.height, parent.height * appCard.appVol))
                                            radius: 15
                                            color: appCard.isAppMuted ? Qt.rgba(1.0, 0.23, 0.19, 0.85) : appCard.modelData.tint

                                            Behavior on height {
                                                enabled: !appDragMouse.pressed
                                                NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                                            }
                                        }

                                        // Top Specular Highlight
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: 1
                                            color: Qt.rgba(1.0, 1.0, 1.0, 0.20)
                                        }
                                    }

                                    MouseArea {
                                        id: appDragMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor

                                        function updateFromMouse(mouseY) {
                                            var frac = 1.0 - Math.max(0, Math.min(1.0, mouseY / height));
                                            appCard.appVol = frac;
                                            if (typeof AudioService.setAppVolume === "function") {
                                                AudioService.setAppVolume(appCard.modelData.id, frac);
                                            }
                                        }

                                        onPressed: (mouse) => updateFromMouse(mouse.y)
                                        onPositionChanged: (mouse) => {
                                            if (pressed) updateFromMouse(mouse.y);
                                        }
                                        onWheel: (wheel) => {
                                            var delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                                            appCard.appVol = Math.max(0, Math.min(1.0, appCard.appVol + delta));
                                        }
                                    }
                                }

                                // Volume Badge
                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    height: 20
                                    width: appPercentText.implicitWidth + 12
                                    radius: 5
                                    color: Qt.rgba(1.0, 1.0, 1.0, 0.07)

                                    Text {
                                        id: appPercentText
                                        anchors.centerIn: parent
                                        text: Math.round(appCard.appVol * 100) + "%"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Qt.rgba(1.0, 1.0, 1.0, 0.80)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
