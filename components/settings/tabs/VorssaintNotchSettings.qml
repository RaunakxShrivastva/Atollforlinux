import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../theme"
import "../../../services"
import "../../../modules/vorssaint/notch"
import "../../../modules/vorssaint/notch/capsules"
import ".."

ColumnLayout {
    id: root
    spacing: 16

    property string currentTab: "layout" // "layout", "content", "activity", "behavior", "companion"

    // Top Header Row with Active Engine Switch
    FormSection {
        Layout.fillWidth: true
        title: "Dynamic Island Engine"

        FormRow {
            label: "Enable Vorssaint macOS Island"
            description: "Switch between Authentic macOS Vorssaint Island and Classic Atoll Notch."
            FormToggle {
                checked: Settings.notchDesign === "vorssaint"
                onToggled: (v) => Settings.set("notchDesign", v ? "vorssaint" : "atoll")
            }
        }
    }

    // Authentic Segmented Tab Row with Popout Island Button
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            Layout.fillWidth: true
            height: 34
            radius: 8
            color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.12)
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 4

                Repeater {
                    model: [
                        { id: "layout", title: "Layout" },
                        { id: "content", title: "Content" },
                        { id: "activity", title: "Activity" },
                        { id: "behavior", title: "Behavior" },
                        { id: "companion", title: "Companion" }
                    ]

                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 6
                        color: root.currentTab === modelData.id ? "#0a84ff" : (tabMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.08) : "transparent")

                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData.title
                            font.pixelSize: 12
                            font.weight: root.currentTab === parent.modelData.id ? Font.DemiBold : Font.Normal
                            color: "#ffffff"
                        }

                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.currentTab = parent.modelData.id
                        }
                    }
                }
            }
        }

        // Test-Open Island Popout Button
        Rectangle {
            width: 34
            height: 34
            radius: 8
            color: openMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.18) : Qt.rgba(1.0, 1.0, 1.0, 0.08)
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.15)
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "↗"
                font.pixelSize: 15
                font.bold: true
                color: "#ffffff"
            }

            MouseArea {
                id: openMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Settings.setVorssaintExpanded(true)
            }
        }
    }

    // ==========================================
    // TAB 1: LAYOUT (NotchLayoutEditor.swift)
    // ==========================================
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 14
        visible: root.currentTab === "layout"

        // Interactive Live Island Canvas (Scaled Preview with Authentic Shape)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 220
            radius: 16
            color: Qt.rgba(1.0, 1.0, 1.0, 0.04)
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.10)
            border.width: 1
            clip: true

            // Scaled Preview using genuine VorssaintNotchShape
            VorssaintNotchShape {
                id: previewIsland
                anchors.horizontalCenter: parent.horizontalCenter
                y: Settings.vorssaintSilhouette === "capsule" ? 24 : 0
                width: (Settings.vorssaintSize === "compact" ? 220 : (Settings.vorssaintSize === "custom" ? Settings.vorssaintCustomWidth * 0.45 : 270))
                height: (Settings.vorssaintSize === "compact" ? 140 : (Settings.vorssaintSize === "custom" ? Settings.vorssaintCustomHeight * 0.35 : 170))
                attached: Settings.vorssaintSilhouette === "notch"
                radius: 18
                fillColor: Settings.vorssaintLiquidGlass ? Qt.rgba(0.08, 0.08, 0.10, 0.95) : "#000000"
                strokeColor: Settings.vorssaintOutlineEnabled ? Qt.rgba(1.0, 1.0, 1.0, 0.35) : "transparent"
                strokeWidth: 1.5

                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutQuad } }
                Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutQuad } }
                Behavior on y { NumberAnimation { duration: 250; easing.type: Easing.OutQuad } }

                // Content inside preview
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    anchors.leftMargin: previewIsland.attached ? previewIsland.shoulder : 10
                    anchors.rightMargin: previewIsland.attached ? previewIsland.shoulder : 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "♫"; font.pixelSize: 11; color: "#ff2d55" }
                        Text { text: "Now Playing"; font.pixelSize: 10; font.bold: true; color: "#ffffff" }
                        Item { Layout.fillWidth: true }
                        Text { text: "⊞"; font.pixelSize: 11; color: Qt.rgba(1.0, 1.0, 1.0, 0.6) }
                    }

                    Item { Layout.fillHeight: true }

                    RowLayout {
                        spacing: 8
                        Rectangle {
                            width: 32; height: 32; radius: 6; color: Qt.rgba(1.0, 1.0, 1.0, 0.15)
                            Text { anchors.centerIn: parent; text: "♫"; font.pixelSize: 13; color: Qt.rgba(1.0, 1.0, 1.0, 0.6) }
                        }
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Preview Track"; font.pixelSize: 10; font.bold: true; color: "#ffffff" }
                            Text { text: "Artist Name"; font.pixelSize: 9; color: Qt.rgba(1.0, 1.0, 1.0, 0.5) }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // Resize corner grip handle
                Rectangle {
                    width: 22
                    height: 22
                    radius: 11
                    color: "#0a84ff"
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    anchors.margins: -4

                    Text {
                        anchors.centerIn: parent
                        text: "⤡"
                        font.pixelSize: 11
                        color: "#ffffff"
                    }
                }
            }

            Text {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.margins: 12
                text: "Interactive canvas: reflecting live " + (Settings.vorssaintSilhouette === "notch" ? "MacBook Notch" : "Floating Capsule") + " geometry"
                font.pixelSize: 11
                color: Qt.rgba(1.0, 1.0, 1.0, 0.45)
            }
        }

        // Silhouette & Geometry Section
        FormSection {
            Layout.fillWidth: true
            title: "Silhouette & Silhouette Mode"

            FormRow {
                label: "Island Silhouette"
                description: "Notch hugs the display top edge with outward shoulder wings; Capsule floats as an independent squircle."
                FormSegmented {
                    options: [
                        { value: "capsule", label: "Capsule (Floating)" },
                        { value: "notch", label: "Notch (Screen Bezel)" }
                    ]
                    value: Settings.vorssaintSilhouette
                    onSelected: (v) => Settings.set("vorssaintSilhouette", v)
                }
            }

            FormRow {
                label: "Expanded Island Size"
                description: "Choose island preset dimensions or configure custom dimensions."
                FormSegmented {
                    options: [
                        { value: "compact", label: "Compact (440×360)" },
                        { value: "spacious", label: "Spacious (540×480)" },
                        { value: "custom", label: "Custom" }
                    ]
                    value: Settings.vorssaintSize
                    onSelected: (v) => Settings.set("vorssaintSize", v)
                }
            }

            FormRow {
                visible: Settings.vorssaintSize === "custom"
                label: "Custom Width"
                FormSlider {
                    from: 360; to: 700; step: 10
                    value: Settings.vorssaintCustomWidth
                    valueText: Math.round(value) + " px"
                    onMoved: (v) => Settings.set("vorssaintCustomWidth", v)
                }
            }

            FormRow {
                visible: Settings.vorssaintSize === "custom"
                label: "Custom Height"
                FormSlider {
                    from: 260; to: 640; step: 10
                    value: Settings.vorssaintCustomHeight
                    valueText: Math.round(value) + " px"
                    onMoved: (v) => Settings.set("vorssaintCustomHeight", v)
                }
            }
        }

        // Appearance & Material Section
        FormSection {
            Layout.fillWidth: true
            title: "Material & Lighting"

            FormRow {
                label: "Liquid Glass Material"
                description: "Frosted dark acrylic glass background with specular lighting."
                FormToggle {
                    checked: Settings.vorssaintLiquidGlass
                    onToggled: (v) => Settings.set("vorssaintLiquidGlass", v)
                }
            }

            FormRow {
                label: "Specular Inner Outline"
                description: "1px continuous specular highlight along the squircle boundary."
                FormToggle {
                    checked: Settings.vorssaintOutlineEnabled
                    onToggled: (v) => Settings.set("vorssaintOutlineEnabled", v)
                }
            }
        }
    }

    // ==========================================
    // TAB 2: CONTENT (NotchContentEditor.swift)
    // ==========================================
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 14
        visible: root.currentTab === "content"

        FormSection {
            Layout.fillWidth: true
            title: "Reopening & Navigation"

            FormRow {
                label: "Default Opening Page"
                description: "Which section the island opens to when opened."
                FormPicker {
                    options: [
                        { value: "music", label: "Now Playing (Music)" },
                        { value: "controls", label: "Controls (Sliders & Toggles)" },
                        { value: "mixer", label: "Volume Mixer (Faders Desk)" },
                        { value: "agents", label: "AI Telemetry (Agents)" },
                        { value: "calendar", label: "Calendar & Events" },
                        { value: "timer", label: "Timer & Pomodoro" },
                        { value: "system", label: "System Monitor" },
                        { value: "captures", label: "Capture Tools" },
                        { value: "clipboard", label: "Clipboard Stack" },
                        { value: "files", label: "File Shelf" },
                        { value: "downloads", label: "Downloads" }
                    ]
                    value: Settings.vorssaintHomeModule
                    onSelected: (v) => Settings.set("vorssaintHomeModule", v)
                }
            }

            FormRow {
                label: "Return to Home Page on Close"
                description: "Reset back to default page when the island is collapsed."
                FormToggle {
                    checked: Settings.vorssaintReturnHome
                    onToggled: (v) => Settings.set("vorssaintReturnHome", v)
                }
            }
        }

        // 16 Modules Overview
        FormSection {
            Layout.fillWidth: true
            title: "Installed Destination Gallery Modules (16 Modules)"

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 8
                columnSpacing: 8

                Repeater {
                    model: [
                        { name: "Now Playing (Music & Lyrics)", icon: "♫", key: "M" },
                        { name: "Volume Mixer (PipeWire Desk)", icon: "🎚", key: "V" },
                        { name: "Controls (Quick Toggles)", icon: "🎛", key: "C" },
                        { name: "AI Telemetry (Claude, Codex, Cursor)", icon: "✦", key: "G" },
                        { name: "Timer & Pomodoro Ruler", icon: "⏱", key: "R" },
                        { name: "Calendar & Meeting Agenda", icon: "📅", key: "A" },
                        { name: "System Monitor & Energy", icon: "⚡", key: "I" },
                        { name: "Screen Capture & OCR", icon: "📸", key: "S" },
                        { name: "Searchable Clipboard Stack", icon: "📋", key: "B" },
                        { name: "Parking File Shelf", icon: "📁", key: "F" },
                        { name: "Active Downloads Observer", icon: "↓", key: "D" },
                        { name: "Camera Live Mirror", icon: "📹", key: "W" },
                        { name: "Desktop Notifications Center", icon: "🔔", key: "N" },
                        { name: "Autosaved Scratchpad Notes", icon: "📝", key: "P" },
                        { name: "Quick Launcher & Tools", icon: "🛠", key: "T" },
                        { name: "Screen Region Watcher", icon: "👁", key: "O" }
                    ]

                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        height: 38
                        radius: 8
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.06)
                        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8
                            Text { text: parent.parent.modelData.icon; font.pixelSize: 13 }
                            Text { text: parent.parent.modelData.name; font.pixelSize: 11; color: "#ffffff"; Layout.fillWidth: true; elide: Text.ElideRight }
                            Text { text: "⌥⌘" + parent.parent.modelData.key; font.pixelSize: 10; color: Qt.rgba(1.0, 1.0, 1.0, 0.45) }
                            Text { text: "✓"; font.pixelSize: 11; font.bold: true; color: "#30d158" }
                        }
                    }
                }
            }
        }
    }

    // ==========================================
    // TAB 3: ACTIVITY (NotchSettings.swift)
    // ==========================================
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 14
        visible: root.currentTab === "activity"

        FormSection {
            Layout.fillWidth: true
            title: "Live Activities & Resting Wings"

            FormRow {
                label: "Live Dancing Equalizer Bars"
                description: "Animated harmonic 4-bar sound wave in the resting capsule wing."
                FormToggle {
                    checked: Settings.vorssaintLiveEqualizer
                    onToggled: (v) => Settings.set("vorssaintLiveEqualizer", v)
                }
            }

            FormRow {
                label: "Synced Karaoke Lyrics"
                description: "Real-time synchronized line scrolling drawer under music player."
                FormToggle {
                    checked: Settings.vorssaintLyricsEnabled
                    onToggled: (v) => Settings.set("vorssaintLyricsEnabled", v)
                }
            }

            FormRow {
                label: "Low Battery Warning Tint"
                description: "Subtly tint island surface red when system battery is critically low."
                FormToggle {
                    checked: Settings.vorssaintLowBatteryTint
                    onToggled: (v) => Settings.set("vorssaintLowBatteryTint", v)
                }
            }
        }
    }

    // ==========================================
    // TAB 4: BEHAVIOR (NotchSettings.swift)
    // ==========================================
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 14
        visible: root.currentTab === "behavior"

        FormSection {
            Layout.fillWidth: true
            title: "Pointer Interaction & Timing"

            FormRow {
                label: "Open Island on Pointer Hover"
                description: "Automatically expand the Dynamic Island when the mouse rests over it."
                FormToggle {
                    checked: Settings.vorssaintOpenOnHover
                    onToggled: (v) => Settings.set("vorssaintOpenOnHover", v)
                }
            }

            FormRow {
                label: "Hover Expand Delay"
                description: "Pointer rest duration before island smoothly expands."
                FormSlider {
                    from: 50; to: 800; step: 10
                    value: Settings.vorssaintHoverDelay * 1000
                    valueText: Math.round(value) + " ms"
                    onMoved: (v) => Settings.set("vorssaintHoverDelay", v / 1000)
                }
            }

            FormRow {
                label: "Close Delay"
                description: "Grace period before collapsing after pointer leaves the island."
                FormSlider {
                    from: 100; to: 1200; step: 25
                    value: Settings.vorssaintCloseDelay * 1000
                    valueText: Math.round(value) + " ms"
                    onMoved: (v) => Settings.set("vorssaintCloseDelay", v / 1000)
                }
            }
        }
    }

    // ==========================================
    // TAB 5: COMPANION (NotchMascotSettings.swift)
    // ==========================================
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 14
        visible: root.currentTab === "companion"

        FormSection {
            Layout.fillWidth: true
            title: "Island Companion Pet (Mascot)"

            FormRow {
                label: "Enable Companion Pet"
                description: "A small friend who lives inside the Dynamic Island and reacts to music."
                FormToggle {
                    checked: Settings.vorssaintMascotEnabled
                    onToggled: (v) => Settings.set("vorssaintMascotEnabled", v)
                }
            }
        }

        // Live Companion Stage Card
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 120
            radius: 14
            color: Qt.rgba(1.0, 1.0, 1.0, 0.05)
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.10)
            border.width: 1

            RowLayout {
                anchors.centerIn: parent
                spacing: 20

                VorssaintMascotView {
                    implicitWidth: 38
                    implicitHeight: 38
                }

                ColumnLayout {
                    spacing: 3
                    Text {
                        text: Settings.vorssaintMascotStyle === "robot" ? "Cyborg Island Companion" : "Minimalist Island Companion"
                        font.pixelSize: 13
                        font.bold: true
                        color: "#ffffff"
                    }
                    Text {
                        text: "Style: " + Settings.vorssaintMascotStyle + " · Shape: " + Settings.vorssaintMascotShape + " · Palette: " + Settings.vorssaintMascotPalette
                        font.pixelSize: 11
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.55)
                    }
                }
            }
        }

        // Mascot Styling
        FormSection {
            Layout.fillWidth: true
            title: "Mascot Styling & Palette"

            FormRow {
                label: "Companion Style"
                FormSegmented {
                    options: [
                        { value: "minimal", label: "Minimal (Ink Eyes)" },
                        { value: "robot", label: "Robot (Glowing Visor)" }
                    ]
                    value: Settings.vorssaintMascotStyle
                    onSelected: (v) => Settings.set("vorssaintMascotStyle", v)
                }
            }

            FormRow {
                label: "Body Shape"
                FormSegmented {
                    options: [
                        { value: "ball", label: "Ball" },
                        { value: "egg", label: "Egg" },
                        { value: "squircle", label: "Squircle" },
                        { value: "pill", label: "Pill" }
                    ]
                    value: Settings.vorssaintMascotShape
                    onSelected: (v) => Settings.set("vorssaintMascotShape", v)
                }
            }

            FormRow {
                label: "Color Palette"
                FormSegmented {
                    options: [
                        { value: "pearl", label: "Pearl" },
                        { value: "matcha", label: "Matcha" },
                        { value: "lavender", label: "Lavender" },
                        { value: "sunset", label: "Sunset" },
                        { value: "sky", label: "Sky" },
                        { value: "butter", label: "Butter" }
                    ]
                    value: Settings.vorssaintMascotPalette
                    onSelected: (v) => Settings.set("vorssaintMascotPalette", v)
                }
            }
        }
    }
}
