import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"
import ".."

// Ported from SettingsView.swift > GeneralSettings.
ColumnLayout {
    spacing: 12

    FormSection {
        Layout.fillWidth: true
        title: "General"

        FormRow {
            label: "Notch System Design"
            description: "Switch between authentic Vorssaint Dynamic Island (macOS port with 16 modules, companion mascot & live equalizer) and Atoll Classic Notch."
            FormPicker {
                options: [
                    { value: "vorssaint", label: "Vorssaint Dynamic Island" },
                    { value: "atoll",     label: "Atoll Classic Notch" }
                ]
                value: Settings.notchDesign || "vorssaint"
                onSelected: (val) => Settings.set("notchDesign", val)
            }
        }

        FormRow {
            label: "Notch Hiding Behavior"
            description: "Choose how and when the notch hides from view."
            FormSegmented {
                options: [
                    { value: "none", label: "Always Visible" },
                    { value: "autohide", label: "Auto Hide" },
                    { value: "always", label: "Always Hide" },
                    { value: "dodge", label: "Dodge Windows" }
                ]
                value: Settings.notchHideMode || "none"
                onSelected: (v) => Settings.set("notchHideMode", v)
            }
        }
        FormRow {
            label: "Hide notch in fullscreen"
            description: "Automatically hide the top notch/island when an app or video is in fullscreen."
            FormToggle {
                checked: Settings.values.hideNotchInFullscreen !== false
                onToggled: (v) => Settings.set("hideNotchInFullscreen", v)
            }
        }
        FormRow {
            label: "Show notch only when media is playing"
            description: "Hide the notch when no media is playing, and reveal it automatically as soon as media starts."
            FormToggle {
                checked: Settings.values.showNotchOnlyWhenMediaPlaying === true
                onToggled: (v) => Settings.set("showNotchOnlyWhenMediaPlaying", v)
            }
        }
        FormRow {
            label: "Minimalistic UI"
            description: "Use a compact closed state with just the album art."
            FormToggle {
                checked: Settings.values.enableMinimalisticUI
                onToggled: (v) => Settings.set("enableMinimalisticUI", v)
            }
        }
        FormRow {
            label: "Settings icon in notch"
            FormToggle {
                checked: Settings.values.settingsIconInNotch
                onToggled: (v) => Settings.set("settingsIconInNotch", v)
            }
        }
        FormRow {
            label: "Open notch on hover"
            FormToggle {
                checked: Settings.values.openNotchOnHover
                onToggled: (v) => Settings.set("openNotchOnHover", v)
            }
        }
        FormRow {
            label: "Minimum hover duration"
            description: "How long the pointer must rest before the notch opens."
            FormSlider {
                from: 0.1
                to: 1.5
                step: 0.05
                trackWidth: 150
                value: Settings.values.minimumHoverDuration
                valueText: Number(Settings.values.minimumHoverDuration).toFixed(2) + " s"
                onMoved: (v) => Settings.set("minimumHoverDuration", v)
            }
        }
        FormRow {
            label: "Extend hover area"
            description: "Open when the pointer is near the notch, not only over it."
            divider: false
            FormToggle {
                checked: Settings.values.extendHoverArea
                onToggled: (v) => Settings.set("extendHoverArea", v)
            }
        }
    }

    FormSection {
        Layout.fillWidth: true
        title: "Displays"

        FormRow {
            label: "Show on all displays"
            FormToggle {
                checked: Settings.values.showOnAllDisplays
                onToggled: (v) => Settings.set("showOnAllDisplays", v)
            }
        }
        FormRow {
            label: "External display style"
            description: "Menu bar sits flush with the top edge; Notch keeps rounded top corners."
            FormPicker {
                options: [
                    { value: "notch", label: "Notch" },
                    { value: "menuBar", label: "Menu bar" },
                    { value: "floating", label: "Floating pill" }
                ]
                value: Settings.values.externalDisplayStyle
                onSelected: (v) => Settings.set("externalDisplayStyle", v)
            }
        }
        FormRow {
            label: "Hide non-notch until hover"
            FormToggle {
                checked: Settings.values.hideNonNotchUntilHover
                onToggled: (v) => Settings.set("hideNonNotchUntilHover", v)
            }
        }
        FormRow {
            label: "Preferred screen"
            description: "Match string of a monitor name; empty = automatic."
            divider: false
            FormTextRow {
                fieldWidth: 150
                text: Settings.values.preferredScreen
                placeholder: "eDP-1"
                onEdited: (t) => Settings.set("preferredScreen", t)
            }
        }
    }

    FormSection {
        Layout.fillWidth: true
        title: "Behaviour"

        FormRow {
            label: "Open last tab by default"
            FormToggle {
                checked: Settings.values.openLastTabByDefault
                onToggled: (v) => Settings.set("openLastTabByDefault", v)
            }
        }
        FormRow {
            label: "Launch at login"
            description: "Start the notch automatically when you sign in."
            divider: false
            FormToggle {
                checked: Settings.values.launchAtLogin === true
                onToggled: (v) => Settings.set("launchAtLogin", v)
            }
        }
        FormRow {
            label: "Auto-close when idle"
            description: "Collapse the notch after the pointer leaves. Off keeps it open until you close it yourself."
            divider: false
            FormToggle {
                checked: Settings.values.autoCloseNotch !== false
                onToggled: (v) => Settings.set("autoCloseNotch", v)
            }
        }
        FormRow {
            label: "Reduce motion"
            description: "Follow the desktop preference, or force motion on/off."
            FormPicker {
                options: [
                    { value: "system", label: "System" },
                    { value: "on", label: "On" },
                    { value: "off", label: "Off" }
                ]
                value: Settings.values.reduceMotion
                onSelected: (v) => Settings.set("reduceMotion", v)
            }
        }
        FormRow {
            label: "Enable gestures"
            FormToggle {
                checked: Settings.values.enableGestures
                onToggled: (v) => Settings.set("enableGestures", v)
            }
        }
        FormRow {
            label: "Close gesture"
            FormToggle {
                enabled: Settings.values.enableGestures
                checked: Settings.values.closeGestureEnabled
                onToggled: (v) => Settings.set("closeGestureEnabled", v)
            }
        }
        FormRow {
            label: "Gesture sensitivity"
            FormSlider {
                from: 50
                to: 400
                step: 10
                trackWidth: 150
                value: Settings.values.gestureSensitivity
                valueText: String(Settings.values.gestureSensitivity)
                onMoved: (v) => Settings.set("gestureSensitivity", v)
            }
        }
        FormRow {
            label: "Horizontal music gestures"
            FormToggle {
                checked: Settings.values.enableHorizontalMusicGestures
                onToggled: (v) => Settings.set("enableHorizontalMusicGestures", v)
            }
        }
        FormRow {
            label: "Music gesture behaviour"
            FormPicker {
                options: [
                    { value: "track", label: "Change track" },
                    { value: "seek", label: "Seek" }
                ]
                value: Settings.values.musicGestureBehavior
                onSelected: (v) => Settings.set("musicGestureBehavior", v)
            }
        }
        FormRow {
            label: "Reverse swipe gestures"
            FormToggle {
                checked: Settings.values.reverseSwipeGestures
                onToggled: (v) => Settings.set("reverseSwipeGestures", v)
            }
        }
        FormRow {
            label: "Reverse scroll gestures"
            divider: false
            FormToggle {
                checked: Settings.values.reverseScrollGestures
                onToggled: (v) => Settings.set("reverseScrollGestures", v)
            }
        }
    }
}
