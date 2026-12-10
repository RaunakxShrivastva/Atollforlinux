import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"
import ".."

// Settings tab for the Shima / Iris Control Center.
ColumnLayout {
    spacing: 12

    FormSection {
        Layout.fillWidth: true
        title: "Control Center"

        FormRow {
            label: "Enable Control Center"
            description: "Show the quick controls and system toggles tab in the notch."
            FormToggle {
                checked: Settings.values.enableControlCenter !== false
                onToggled: (v) => Settings.set("enableControlCenter", v)
            }
        }

        FormRow {
            label: "Accent colour"
            description: "Active toggle button tint (defaults to Shima gold)."
            divider: false
            FormColorRow {
                value: Settings.controlCenterAccentColor
                palette: [
                    "#e5b567", "#ff9f0a", "#ffd60a", "#ff453a", "#ff2d55", "#bf5af2",
                    "#5e5ce6", "#0a84ff", "#64d2ff", "#40c8e0", "#30d158", "#8e8e93"
                ]
                onSelected: (col) => Settings.set("controlCenterAccent", col)
            }
        }
    }

    FormSection {
        Layout.fillWidth: true
        title: "Layout & Modules"

        FormRow {
            label: "Show sliders"
            description: "Brightness, Volume and Microphone vertical sliders."
            FormToggle {
                checked: Settings.values.controlCenterShowSliders !== false
                onToggled: (v) => Settings.set("controlCenterShowSliders", v)
            }
        }

        FormRow {
            label: "Show media card"
            description: "Media player card with album art and transport buttons."
            FormToggle {
                checked: Settings.values.controlCenterShowMedia !== false
                onToggled: (v) => Settings.set("controlCenterShowMedia", v)
            }
        }

        FormRow {
            label: "Show device & record pills"
            description: "Quick links to Audio Devices (pavucontrol) and Screen Recorder."
            FormToggle {
                checked: Settings.values.controlCenterShowPills !== false
                onToggled: (v) => Settings.set("controlCenterShowPills", v)
            }
        }

        FormRow {
            label: "Show notification strip"
            description: "Compact notification status banner at the bottom."
            divider: false
            FormToggle {
                checked: Settings.values.controlCenterShowNotifications !== false
                onToggled: (v) => Settings.set("controlCenterShowNotifications", v)
            }
        }
    }
}
