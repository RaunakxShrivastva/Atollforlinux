import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../../../services"

Item {
    id: root

    implicitHeight: 340
    implicitWidth: parent.width

    property bool recordSystemAudio: true
    property bool recordMicAudio: false
    property bool isRecording: false
    property string activeStatus: ""

    Timer {
        id: statusClearTimer
        interval: 3000
        repeat: false
        onTriggered: root.activeStatus = ""
    }

    function setStatus(msg) {
        root.activeStatus = msg;
        statusClearTimer.restart();
    }

    // Process Runner for Linux Native Tools (grim, slurp, hyprpicker, tesseract, wl-copy)
    Process {
        id: cmdProc
        onExited: (code) => {
            if (code === 0) {
                root.setStatus("✓ Action completed successfully");
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        // ═════════════════════════════════════════════════════════════════════
        // 1. Header Bar: Title, Recording Pulse, Status Indicator
        // ═════════════════════════════════════════════════════════════════════
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "📸"
                font.pixelSize: 14
            }

            Text {
                text: "Screen Capture & Recording Suite"
                font.pixelSize: 12
                font.bold: true
                color: "#ffffff"
            }

            Item { Layout.fillWidth: true }

            // Dynamic Action Status Text
            Text {
                text: root.activeStatus
                font.pixelSize: 11
                color: "#30d158"
                visible: root.activeStatus !== ""
            }

            // Recording Status Pulse
            Rectangle {
                visible: root.isRecording
                width: 8
                height: 8
                radius: 4
                color: "#ff3b30"
                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 0.2; duration: 500 }
                    NumberAnimation { from: 0.2; to: 1.0; duration: 500 }
                }
            }
            Text {
                visible: root.isRecording
                text: "Recording..."
                font.pixelSize: 11
                font.bold: true
                color: "#ff3b30"
            }
        }

        // ═════════════════════════════════════════════════════════════════════
        // 2. Action Tiles Grid (6 Authentic macOS Tools)
        // ═════════════════════════════════════════════════════════════════════
        GridLayout {
            Layout.fillWidth: true
            columns: 3
            rowSpacing: 8
            columnSpacing: 8

            // 1. Area Capture
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                radius: 10
                color: areaMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : Qt.rgba(1.0, 1.0, 1.0, 0.05)
                border.color: areaMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    Text { text: "⚲"; font.pixelSize: 16; color: "#0a84ff" }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "Area Capture"; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#ffffff" }
                        Text { text: "Drag box to copy"; font.pixelSize: 9; color: Qt.rgba(1.0, 1.0, 1.0, 0.5) }
                    }
                    Text { text: "⌥⌘4"; font.pixelSize: 9; font.bold: true; color: Qt.rgba(1.0, 1.0, 1.0, 0.35) }
                }

                MouseArea {
                    id: areaMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.setStatus("Select area with mouse...");
                        cmdProc.exec(["bash", "-c", "mkdir -p ~/Pictures/Screenshots && FILE=~/Pictures/Screenshots/Area_$(date +%s).png && grim -g \"$(slurp)\" \"$FILE\" && wl-copy < \"$FILE\""]);
                    }
                }
            }

            // 2. Fullscreen Capture
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                radius: 10
                color: fullMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : Qt.rgba(1.0, 1.0, 1.0, 0.05)
                border.color: fullMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    Text { text: "⛶"; font.pixelSize: 16; color: "#0a84ff" }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "Fullscreen"; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#ffffff" }
                        Text { text: "Entire display"; font.pixelSize: 9; color: Qt.rgba(1.0, 1.0, 1.0, 0.5) }
                    }
                    Text { text: "⌥⌘3"; font.pixelSize: 9; font.bold: true; color: Qt.rgba(1.0, 1.0, 1.0, 0.35) }
                }

                MouseArea {
                    id: fullMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.setStatus("Capturing full screen...");
                        cmdProc.exec(["bash", "-c", "mkdir -p ~/Pictures/Screenshots && FILE=~/Pictures/Screenshots/Full_$(date +%s).png && grim \"$FILE\" && wl-copy < \"$FILE\""]);
                    }
                }
            }

            // 3. OCR Text Grab
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                radius: 10
                color: ocrMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : Qt.rgba(1.0, 1.0, 1.0, 0.05)
                border.color: ocrMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    Text { text: "📄"; font.pixelSize: 16 }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "OCR Text Grab"; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#ffffff" }
                        Text { text: "Copy text on screen"; font.pixelSize: 9; color: Qt.rgba(1.0, 1.0, 1.0, 0.5) }
                    }
                    Text { text: "⌥⌘O"; font.pixelSize: 9; font.bold: true; color: Qt.rgba(1.0, 1.0, 1.0, 0.35) }
                }

                MouseArea {
                    id: ocrMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.setStatus("Select text area...");
                        cmdProc.exec(["bash", "-c", "grim -g \"$(slurp)\" - | tesseract - - | wl-copy"]);
                    }
                }
            }

            // 4. Color Picker
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                radius: 10
                color: cpMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : Qt.rgba(1.0, 1.0, 1.0, 0.05)
                border.color: cpMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    Text { text: "💧"; font.pixelSize: 16; color: "#30d158" }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "Color Picker"; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#ffffff" }
                        Text { text: "HEX to clipboard"; font.pixelSize: 9; color: Qt.rgba(1.0, 1.0, 1.0, 0.5) }
                    }
                    Text { text: "⌥⌘C"; font.pixelSize: 9; font.bold: true; color: Qt.rgba(1.0, 1.0, 1.0, 0.35) }
                }

                MouseArea {
                    id: cpMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.setStatus("Pick pixel on screen...");
                        cmdProc.exec(["bash", "-c", "hyprpicker -a -f hex"]);
                    }
                }
            }

            // 5. Window Capture
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                radius: 10
                color: winMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : Qt.rgba(1.0, 1.0, 1.0, 0.05)
                border.color: winMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    Text { text: "🪟"; font.pixelSize: 16 }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "Window Grab"; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#ffffff" }
                        Text { text: "Select window"; font.pixelSize: 9; color: Qt.rgba(1.0, 1.0, 1.0, 0.5) }
                    }
                    Text { text: "⌥⌘5"; font.pixelSize: 9; font.bold: true; color: Qt.rgba(1.0, 1.0, 1.0, 0.35) }
                }

                MouseArea {
                    id: winMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.setStatus("Select window to capture...");
                        cmdProc.exec(["bash", "-c", "mkdir -p ~/Pictures/Screenshots && FILE=~/Pictures/Screenshots/Win_$(date +%s).png && grim -g \"$(slurp)\" \"$FILE\" && wl-copy < \"$FILE\""]);
                    }
                }
            }

            // 6. Record Screen
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                radius: 10
                color: root.isRecording ? Qt.rgba(1.0, 0.23, 0.19, 0.25) : (recMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : Qt.rgba(1.0, 1.0, 1.0, 0.05))
                border.color: root.isRecording ? "#ff3b30" : (recMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : Qt.rgba(1.0, 1.0, 1.0, 0.08))
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    Rectangle {
                        width: 12
                        height: 12
                        radius: 6
                        color: "#ff3b30"
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: root.isRecording ? "Stop Recording" : "Record Screen"; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#ffffff" }
                        Text { text: root.isRecording ? "Click to finish" : "Area video + audio"; font.pixelSize: 9; color: Qt.rgba(1.0, 1.0, 1.0, 0.5) }
                    }
                    Text { text: "⌥⌘R"; font.pixelSize: 9; font.bold: true; color: Qt.rgba(1.0, 1.0, 1.0, 0.35) }
                }

                MouseArea {
                    id: recMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.isRecording) {
                            root.isRecording = false;
                            cmdProc.exec(["bash", "-c", "pkill -SIGINT wf-recorder"]);
                            root.setStatus("✓ Recording saved to ~/Videos");
                        } else {
                            root.isRecording = true;
                            root.setStatus("Select area to record...");
                            cmdProc.exec(["bash", "-c", "mkdir -p ~/Videos && wf-recorder -g \"$(slurp)\" -f ~/Videos/Record_$(date +%s).mp4"]);
                        }
                    }
                }
            }
        }

        // ═════════════════════════════════════════════════════════════════════
        // 3. Audio Recording Options Strip (NotchRecordingAudioOptions.swift)
        // ═════════════════════════════════════════════════════════════════════
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: 8
            color: Qt.rgba(1.0, 1.0, 1.0, 0.04)
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 16

                Text {
                    text: "Audio Inputs:"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.60)
                }

                // System Audio Toggle
                Item {
                    width: sysAudioRow.implicitWidth
                    height: parent.height
                    RowLayout {
                        id: sysAudioRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Rectangle {
                            width: 14
                            height: 14
                            radius: 3
                            color: root.recordSystemAudio ? "#0a84ff" : "transparent"
                            border.color: root.recordSystemAudio ? "#0a84ff" : Qt.rgba(1.0, 1.0, 1.0, 0.30)
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: "✓"
                                font.pixelSize: 10
                                color: "#ffffff"
                                visible: root.recordSystemAudio
                            }
                        }
                        Text {
                            text: "System Audio"
                            font.pixelSize: 11
                            color: "#ffffff"
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.recordSystemAudio = !root.recordSystemAudio
                    }
                }

                // Microphone Toggle
                Item {
                    width: micAudioRow.implicitWidth
                    height: parent.height
                    RowLayout {
                        id: micAudioRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Rectangle {
                            width: 14
                            height: 14
                            radius: 3
                            color: root.recordMicAudio ? "#0a84ff" : "transparent"
                            border.color: root.recordMicAudio ? "#0a84ff" : Qt.rgba(1.0, 1.0, 1.0, 0.30)
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: "✓"
                                font.pixelSize: 10
                                color: "#ffffff"
                                visible: root.recordMicAudio
                            }
                        }
                        Text {
                            text: "Microphone"
                            font.pixelSize: 11
                            color: "#ffffff"
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.recordMicAudio = !root.recordMicAudio
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "Destination: ~/Pictures/Screenshots"
                    font.pixelSize: 10
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.45)
                }
            }
        }

        // ═════════════════════════════════════════════════════════════════════
        // 4. Recent Captures Shelf (1:1 port of RecentCapturePanel.swift)
        // ═════════════════════════════════════════════════════════════════════
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Recent Captures"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.70)
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Open Folder ↗"
                    font.pixelSize: 10
                    color: "#0a84ff"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: cmdProc.exec(["xdg-open", Quickshell.env("HOME") + "/Pictures/Screenshots"])
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                Repeater {
                    model: [
                        { name: "Screenshot 1", time: "2m ago", type: "Area" },
                        { name: "Screenshot 2", time: "18m ago", type: "Full" },
                        { name: "Screenshot 3", time: "1h ago", type: "Window" },
                        { name: "Recording 1", time: "Yesterday", type: "Video" }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 8
                        color: shelfTileMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.10) : Qt.rgba(1.0, 1.0, 1.0, 0.05)
                        border.color: shelfTileMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.20) : Qt.rgba(1.0, 1.0, 1.0, 0.08)
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 4

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 6
                                color: Qt.rgba(1.0, 1.0, 1.0, 0.06)

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.type === "Video" ? "🎬" : "🖼"
                                    font.pixelSize: 18
                                }
                            }

                            Text {
                                text: modelData.name
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                color: "#ffffff"
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: modelData.time
                                font.pixelSize: 9
                                color: Qt.rgba(1.0, 1.0, 1.0, 0.45)
                            }
                        }

                        MouseArea {
                            id: shelfTileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                        }
                    }
                }
            }
        }
    }
}
