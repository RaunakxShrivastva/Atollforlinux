import QtQuick
import QtQuick.Layouts
import "../../../../services"

Item {
    id: root

    property string currentModule: Settings.vorssaintActiveModule
    property bool showingSections: false
    property bool pinned: false

    signal toggleSections()
    signal settingsClicked()
    signal closeClicked()
    signal lyricsToggled()

    implicitHeight: 38
    implicitWidth: parent.width

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 12

        // Left: Module Indicator or Back Chevron
        RowLayout {
            spacing: 8

            // When in sections gallery, show Back button
            Rectangle {
                visible: root.showingSections
                width: 60
                height: 26
                radius: 8
                color: backMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.15) : Qt.rgba(1.0, 1.0, 1.0, 0.08)

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 4
                    Text { text: "‹"; font.pixelSize: 14; font.bold: true; color: "#ffffff" }
                    Text { text: "Back"; font.pixelSize: 11; font.weight: Font.Medium; color: "#ffffff" }
                }

                MouseArea {
                    id: backMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleSections()
                }
            }

            // Normal Module Indicator (when showing module content)
            RowLayout {
                visible: !root.showingSections
                spacing: 6
                Text {
                    text: root.moduleIcon(root.currentModule)
                    font.pixelSize: 13
                    color: root.moduleTint(root.currentModule)
                }
                Text {
                    text: root.moduleTitle(root.currentModule)
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: "#ffffff"
                }
            }
        }

        Item { Layout.fillWidth: true }

        // Center: Subtle Camera Notch Gap / Clearance
        Item {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 1
        }

        Item { Layout.fillWidth: true }

        // Right: Module Specific Actions + Sections Grid Button + Close
        RowLayout {
            spacing: 8

            // Lyrics toggle (when on music module and not in sections)
            Rectangle {
                visible: root.currentModule === "music" && !root.showingSections
                width: 28
                height: 28
                radius: 8
                color: lyricsMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : Qt.rgba(1.0, 1.0, 1.0, 0.06)

                Text {
                    anchors.centerIn: parent
                    text: "🎤"
                    font.pixelSize: 11
                }

                MouseArea {
                    id: lyricsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.lyricsToggled()
                }
            }

            // 4-Dot Destination Gallery Grid Button (NotchSectionsButton)
            Rectangle {
                width: 28
                height: 28
                radius: 8
                color: root.showingSections
                    ? Qt.rgba(0.04, 0.52, 1.0, 0.35)
                    : (secMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : Qt.rgba(1.0, 1.0, 1.0, 0.06))
                border.color: root.showingSections ? "#0a84ff" : "transparent"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "⊞"
                    font.pixelSize: 13
                    font.bold: true
                    color: root.showingSections ? "#ffffff" : Qt.rgba(1.0, 1.0, 1.0, 0.75)
                }

                MouseArea {
                    id: secMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleSections()
                }
            }

            // Pin Toggle Button
            Rectangle {
                width: 28
                height: 28
                radius: 8
                color: root.pinned ? Qt.rgba(0.04, 0.52, 1.0, 0.35) : (pinMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : Qt.rgba(1.0, 1.0, 1.0, 0.06))
                border.color: root.pinned ? "#0a84ff" : "transparent"
                border.width: root.pinned ? 1 : 0

                Text {
                    anchors.centerIn: parent
                    text: "📌"
                    font.pixelSize: 11
                    opacity: root.pinned ? 1.0 : 0.60
                }

                MouseArea {
                    id: pinMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Settings.toggleVorssaintPinned()
                }
            }

            // Settings Button
            Rectangle {
                width: 28
                height: 28
                radius: 8
                color: setMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : Qt.rgba(1.0, 1.0, 1.0, 0.06)

                Text {
                    anchors.centerIn: parent
                    text: "⚙"
                    font.pixelSize: 12
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.75)
                }

                MouseArea {
                    id: setMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.settingsClicked()
                }
            }

            // Close / Collapse Button
            Rectangle {
                width: 28
                height: 28
                radius: 8
                color: closeMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : Qt.rgba(1.0, 1.0, 1.0, 0.06)

                Text {
                    anchors.centerIn: parent
                    text: "✕"
                    font.pixelSize: 10
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.75)
                }

                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeClicked()
                }
            }
        }
    }

    function moduleTitle(mod) {
        switch (mod) {
            case "controls": return "Controls";
            case "mixer": return "Volume Mixer";
            case "music": return "Now Playing";
            case "agents": return "AI Telemetry";
            case "calendar": return "Calendar";
            case "timer": return "Timer & Pomodoro";
            case "system": return "System Monitor";
            case "captures": return "Capture Tools";
            case "clipboard": return "Clipboard";
            case "files": return "File Shelf";
            case "downloads": return "Downloads";
            case "camera": return "Camera Mirror";
            case "notifications": return "Notifications";
            case "scratchpad": return "Scratchpad";
            case "tools": return "Quick Tools";
            case "watch": return "Screen Watch";
            default: return "Dynamic Island";
        }
    }

    function moduleIcon(mod) {
        switch (mod) {
            case "controls": return "🎛";
            case "mixer": return "🎚";
            case "music": return "♫";
            case "agents": return "✦";
            case "calendar": return "📅";
            case "timer": return "⏱";
            case "system": return "⚡";
            case "captures": return "📸";
            case "clipboard": return "📋";
            case "files": return "📁";
            case "downloads": return "↓";
            case "camera": return "📹";
            case "notifications": return "🔔";
            case "scratchpad": return "📝";
            case "tools": return "🛠";
            case "watch": return "👁";
            default: return "";
        }
    }

    function moduleTint(mod) {
        switch (mod) {
            case "music": return "#ff2d55";
            case "mixer": return "#0a84ff";
            case "agents": return "#af52de";
            case "timer": return "#ff9f0a";
            case "calendar": return "#ff3b30";
            case "system": return "#30d158";
            case "captures": return "#64d2ff";
            default: return "#ffffff";
        }
    }
}
