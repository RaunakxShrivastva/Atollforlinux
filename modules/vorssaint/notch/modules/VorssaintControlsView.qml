import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../../services"

Item {
    id: root

    implicitHeight: 210
    implicitWidth: parent.width

    readonly property real currentVol: (typeof AudioService !== "undefined" && AudioService.volume !== undefined && !isNaN(AudioService.volume)) ? AudioService.volume : 0.80
    property real currentBright: 0.85

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // ── 1. Top Row: Volume & Brightness Pill Sliders (1:1 with dd326b5b.jpg) ──
        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            // Volume Slider Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: (AudioService.muted || root.currentVol <= 0.01) ? "🔇" : "🔊"
                    font.pixelSize: 13
                    color: "#ffffff"
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 10
                    radius: 5
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.18)
                    clip: true

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * root.currentVol
                        radius: 5
                        color: "#ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function updateVol(mx) {
                            var frac = Math.max(0, Math.min(1.0, mx / width));
                            AudioService.setVolume(frac);
                        }
                        onPressed: (mouse) => updateVol(mouse.x)
                        onPositionChanged: (mouse) => { if (pressed) updateVol(mouse.x); }
                    }
                }

                Text {
                    text: "⌄"
                    font.pixelSize: 12
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.60)
                }
            }

            // Brightness Slider Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "🔆"
                    font.pixelSize: 13
                    color: "#ffffff"
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 10
                    radius: 5
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.18)
                    clip: true

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * root.currentBright
                        radius: 5
                        color: "#ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function updateBright(mx) {
                            root.currentBright = Math.max(0, Math.min(1.0, mx / width));
                        }
                        onPressed: (mouse) => updateBright(mouse.x)
                        onPositionChanged: (mouse) => { if (pressed) updateBright(mouse.x); }
                    }
                }
            }
        }

        // ── 2. Middle Row: Inset Compact Media Card ──
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 64
            radius: 12
            color: Qt.rgba(1.0, 1.0, 1.0, 0.06)
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.10)
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 12

                // Square Album Art
                Rectangle {
                    width: 44
                    height: 44
                    radius: 8
                    color: "#1c1c1e"
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: MPRISService.albumArtUrl || ""
                        fillMode: Image.PreserveAspectCrop
                        visible: MPRISService.albumArtUrl !== ""
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "♫"
                        font.pixelSize: 18
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.35)
                        visible: !MPRISService.albumArtUrl
                    }
                }

                // Track Title & Artist
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: MPRISService.trackTitle || "Not Playing"
                        font.pixelSize: 12
                        font.bold: true
                        color: "#ffffff"
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        text: MPRISService.trackArtist || "Choose music from your player"
                        font.pixelSize: 11
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.65)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Media Controls: ◀◀  ▶  ▶▶ (1:1 with photo 7)
                RowLayout {
                    spacing: 12
                    Text {
                        text: "◀◀"
                        font.pixelSize: 13
                        color: "#ffffff"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: MPRISService.previous()
                        }
                    }
                    Text {
                        text: MPRISService.playbackState === "Playing" ? "❚❚" : "▶"
                        font.pixelSize: 15
                        color: "#ffffff"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: MPRISService.playPause()
                        }
                    }
                    Text {
                        text: "▶▶"
                        font.pixelSize: 13
                        color: "#ffffff"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: MPRISService.next()
                        }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                z: -1
                cursorShape: Qt.PointingHandCursor
                onClicked: Settings.set("vorssaintActiveModule", "music")
            }
        }

        // ── 3. Bottom Row: Circular Action Shortcuts (Volume Mixer & Timer) ──
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 50

            // Volume Mixer Button
            ColumnLayout {
                spacing: 6
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 44
                    height: 44
                    radius: 22
                    color: vmMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : Qt.rgba(1.0, 1.0, 1.0, 0.10)
                    border.color: Qt.rgba(1.0, 1.0, 1.0, 0.16)
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "🔊"
                        font.pixelSize: 18
                    }

                    MouseArea {
                        id: vmMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Settings.set("vorssaintActiveModule", "mixer")
                    }
                }
                Text {
                    text: "Volume mixer"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.85)
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            // Timer Button
            ColumnLayout {
                spacing: 6
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 44
                    height: 44
                    radius: 22
                    color: timerMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : Qt.rgba(1.0, 1.0, 1.0, 0.10)
                    border.color: Qt.rgba(1.0, 1.0, 1.0, 0.16)
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "⏱"
                        font.pixelSize: 18
                    }

                    MouseArea {
                        id: timerMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Settings.set("vorssaintActiveModule", "timer")
                    }
                }
                Text {
                    text: "Timer"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.85)
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }
    }
}
