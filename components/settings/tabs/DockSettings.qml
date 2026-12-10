import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"
import ".."

// Settings tab for Atoll Native Dock (Complete suite: ii, Hyprland, Python).
// Fully native, zero external dependencies, live reactive configuration.
ColumnLayout {
    id: root
    spacing: 12

    // ──────────────────── Section 1: Design & Styles ────────────────────
    FormSection {
        Layout.fillWidth: true
        title: "Design & Style"

        FormRow {
            label: "Enable Dock"
            description: "Display the native dock on your screen."
            FormToggle {
                checked: Settings.values.dockEnabled !== false
                onToggled: (v) => Settings.set("dockEnabled", v)
            }
        }

        FormRow {
            label: "Design Style"
            description: "Choose between authentic ii (Modular Island / Liquid Glass), macOS (Hyprland), or Obsidian (Python)."
            FormSegmented {
                options: [
                    { value: "ii", label: "ii (Island / Mac)" },
                    { value: "hyprland", label: "macOS (Glass)" },
                    { value: "python", label: "Obsidian" }
                ]
                value: Settings.dockStyle
                onSelected: (v) => Settings.set("dockStyle", v)
            }
        }

        FormRow {
            visible: Settings.dockStyle === "ii"
            label: "Platter Architecture"
            description: "Choose between continuous macOS Liquid Glass, separate Modular Islands, or Matte Dark."
            FormSegmented {
                options: [
                    { value: "mac", label: "macOS Liquid Glass" },
                    { value: "island", label: "Modular Islands" },
                    { value: "matte", label: "Matte Charcoal" }
                ]
                value: Settings.dockPlatterStyle || "mac"
                onSelected: (v) => {
                    Settings.set("dockPlatterStyle", v);
                    Settings.set("dockIslands", v === "island");
                }
            }
        }

        FormRow {
            visible: Settings.dockStyle === "ii" && Settings.dockPlatterStyle === "mac"
            label: "Platter Color Theme"
            description: "Color tone for the frosted liquid glass platter."
            FormSegmented {
                options: [
                    { value: "clear", label: "Clear Glass (macOS)" },
                    { value: "light", label: "Light Glass" },
                    { value: "auto", label: "Dark Glass" },
                    { value: "liquid", label: "Vibrant Glass" }
                ]
                value: Settings.dockColorTheme || "clear"
                onSelected: (v) => Settings.set("dockColorTheme", v)
            }
        }

        FormRow {
            visible: Settings.dockStyle === "ii" && Settings.dockPlatterStyle === "mac"
            label: "Glass Translucency"
            description: "Opacity of the frosted liquid glass backdrop."
            FormSlider {
                from: 0.0
                to: 1.0
                step: 0.02
                value: Settings.dockGlassOpacity !== undefined ? Settings.dockGlassOpacity : 0.20
                valueText: Math.round(value * 100) + "%"
                onMoved: (v) => Settings.set("dockGlassOpacity", Math.round(v * 100) / 100)
            }
        }

        FormRow {
            visible: Settings.dockStyle === "ii" && Settings.dockPlatterStyle === "mac"
            label: "Apple Specular Bevel Highlight"
            description: "Add authentic 1px specular shine along the top edge and glass border."
            FormToggle {
                checked: Settings.values.dockShowSpecularBorder !== false
                onToggled: (v) => Settings.set("dockShowSpecularBorder", v)
            }
        }

        FormRow {
            visible: Settings.dockStyle === "ii" && Settings.dockPlatterStyle === "mac"
            label: "Multi-layer Drop Shadows"
            description: "Render deep floating shadows under the dock platter."
            FormToggle {
                checked: Settings.values.dockShowDropShadow !== false
                onToggled: (v) => Settings.set("dockShowDropShadow", v)
            }
        }

        FormRow {
            visible: Settings.dockStyle === "ii" && Settings.dockPlatterStyle === "island"
            label: "Island capsule spacing"
            description: "Distance between separate island capsules."
            FormSlider {
                from: 4
                to: 24
                step: 2
                value: Settings.dockIslandSpacing
                valueText: Math.round(value) + " px"
                onMoved: (v) => Settings.set("dockIslandSpacing", Math.round(v))
            }
        }

        FormRow {
            label: "Position"
            description: "Screen edge where the dock resides."
            FormSegmented {
                options: [
                    { value: "bottom", label: "Bottom" },
                    { value: "top", label: "Top" },
                    { value: "left", label: "Left" },
                    { value: "right", label: "Right" }
                ]
                value: Settings.dockPosition
                onSelected: (v) => Settings.set("dockPosition", v)
            }
        }

        FormRow {
            label: "Icon size"
            description: "Base size of dock application icons."
            FormSlider {
                from: 32
                to: 72
                step: 2
                value: Settings.dockSize
                valueText: Math.round(value) + " px"
                onMoved: (v) => Settings.set("dockSize", Math.round(v))
            }
        }

        FormRow {
            label: "Icon spacing"
            description: "Horizontal space between adjacent dock icons."
            FormSlider {
                from: 0
                to: 16
                step: 1
                value: Settings.dockIconSpacing
                valueText: Math.round(value) + " px"
                onMoved: (v) => Settings.set("dockIconSpacing", Math.round(v))
            }
        }

        FormRow {
            label: "Corner radius"
            description: "Roundness of the dock platter capsule."
            FormSlider {
                from: 10
                to: 36
                step: 1
                value: Settings.dockCornerRadius
                valueText: Math.round(value) + " px"
                onMoved: (v) => Settings.set("dockCornerRadius", Math.round(v))
            }
        }

        FormRow {
            label: "Floating platter"
            description: "Float dock with margin away from screen edge."
            FormToggle {
                checked: Settings.values.dockFloating !== false
                onToggled: (v) => Settings.set("dockFloating", v)
            }
        }

        FormRow {
            visible: Settings.dockFloating
            label: "Edge margin"
            description: "Gap between screen edge and dock platter."
            divider: false
            FormSlider {
                from: 0
                to: 30
                step: 1
                value: Settings.dockEdgeGap
                valueText: Math.round(value) + " px"
                onMoved: (v) => Settings.set("dockEdgeGap", Math.round(v))
            }
        }
    }

    // ──────────────────── Section 2: Icon Themes & Styling ────────────────────
    FormSection {
        visible: Settings.dockStyle === "ii"
        Layout.fillWidth: true
        title: "Icon Themes & Styling"

        FormRow {
            label: "Icon Theme"
            description: "Choose icon presentation: macOS Apple squircles, standard system icons, or monochrome."
            FormSegmented {
                options: [
                    { value: "macos", label: "macOS Squircles" },
                    { value: "system", label: "System Icons" },
                    { value: "monochrome", label: "Monochrome" }
                ]
                value: Settings.dockIconTheme || "macos"
                onSelected: (v) => Settings.set("dockIconTheme", v)
            }
        }

        FormRow {
            visible: Settings.dockIconTheme !== "system"
            label: "Shape Mask Geometry"
            description: "Contour geometry applied to app icons."
            FormSegmented {
                options: [
                    { value: "Squircle", label: "Squircle" },
                    { value: "Circle", label: "Circle" },
                    { value: "RoundedSquare", label: "Rounded" },
                    { value: "Square", label: "Square" },
                    { value: "Burst", label: "Burst" }
                ]
                value: Settings.dockShapeMask
                onSelected: (v) => Settings.set("dockShapeMask", v)
            }
        }

        FormRow {
            label: "Section dividers"
            description: "Display subtle divider lines separating apps, media, and widgets."
            FormToggle {
                checked: Settings.values.dockShowDividers !== false
                onToggled: (v) => Settings.set("dockShowDividers", v)
            }
        }

        FormRow {
            label: "Notification badges"
            description: "Display notification badge counter dot on running apps."
            FormToggle {
                checked: Settings.values.dockShowNotificationBadges !== false
                onToggled: (v) => Settings.set("dockShowNotificationBadges", v)
            }
        }

        FormRow {
            label: "Dim inactive apps"
            description: "Dim icons of apps that are not currently running."
            divider: false
            FormToggle {
                checked: Settings.values.dockDimInactiveIcons === true
                onToggled: (v) => Settings.set("dockDimInactiveIcons", v)
            }
        }
    }

    // ──────────────────── Section 3: Embedded Widgets ────────────────────
    FormSection {
        Layout.fillWidth: true
        title: "Embedded Widgets"
        footer: "Widgets embed directly into the dock platter with live interactive playback, data, and 3D icons."

        FormRow {
            label: "Media player & music control"
            description: "Live track info, album art, play/pause and skip controls embedded in the dock."
            FormToggle {
                checked: Settings.values.dockEnableMedia !== false
                onToggled: (v) => Settings.set("dockEnableMedia", v)
            }
        }

        FormRow {
            label: "Weather widget"
            description: "Display live temperature and 3D weather illustration badge in the dock."
            FormToggle {
                checked: Settings.values.dockEnableWeather === true
                onToggled: (v) => Settings.set("dockEnableWeather", v)
            }
        }

        FormRow {
            label: "Digital clock widget"
            description: "Display Google Sans Flex condensed stacked clock pill in the dock."
            FormToggle {
                checked: Settings.values.dockEnableClock !== false
                onToggled: (v) => Settings.set("dockEnableClock", v)
            }
        }

        FormRow {
            label: "Battery status widget"
            description: "Display live battery percentage, charging indicator, and duration pill."
            FormToggle {
                checked: Settings.values.dockEnableBattery !== false
                onToggled: (v) => Settings.set("dockEnableBattery", v)
            }
        }

        FormRow {
            label: "Tasks & To-do widget"
            description: "Interactive tasks pill with TickTick / Google Tasks integration."
            FormToggle {
                checked: Settings.values.dockEnableTasks !== false
                onToggled: (v) => Settings.set("dockEnableTasks", v)
            }
        }

        FormRow {
            label: "Pomodoro focus timer"
            description: "Focus sessions, short and long breaks with live progress ring on the dock."
            FormToggle {
                checked: Settings.values.dockEnablePomodoro === true
                onToggled: (v) => {
                    Settings.set("dockEnablePomodoro", v);
                    Settings.set("dockUtilityWidgets", []);
                }
            }
        }

        FormRow {
            label: "AI & LLM usage tracker"
            description: "Live tracking of Claude, ChatGPT, Antigravity, and AI plan usage on the dock."
            FormToggle {
                checked: Settings.values.dockEnableAiUsage === true
                onToggled: (v) => {
                    Settings.set("dockEnableAiUsage", v);
                    Settings.set("dockUtilityWidgets", []);
                }
            }
        }

        FormRow {
            label: "Disk storage monitor"
            description: "Live storage monitor showing used and free space with pie gauge indicator."
            FormToggle {
                checked: Settings.values.dockEnableDisk === true
                onToggled: (v) => {
                    Settings.set("dockEnableDisk", v);
                    Settings.set("dockUtilityWidgets", []);
                }
            }
        }

        FormRow {
            label: "Countdown timer"
            description: "Quick countdown timer with visual progress ring right on the dock platter."
            FormToggle {
                checked: Settings.values.dockEnableTimer === true
                onToggled: (v) => {
                    Settings.set("dockEnableTimer", v);
                    Settings.set("dockUtilityWidgets", []);
                }
            }
        }

        FormRow {
            label: "Stopwatch with laps"
            description: "Precision stopwatch with lap counting on the dock."
            FormToggle {
                checked: Settings.values.dockEnableStopwatch === true
                onToggled: (v) => {
                    Settings.set("dockEnableStopwatch", v);
                    Settings.set("dockUtilityWidgets", []);
                }
            }
        }

        FormRow {
            label: "Shelf file staging area"
            description: "Drag & drop staging shelf to hold files in transit between apps."
            FormToggle {
                checked: Settings.values.dockEnableShelf !== false
                onToggled: (v) => {
                    Settings.set("dockEnableShelf", v);
                    Settings.set("dockUtilityWidgets", []);
                }
            }
        }

        FormRow {
            label: "Recent screenshots access"
            description: "Instant access to latest screen captures to drag directly into apps."
            FormToggle {
                checked: Settings.values.dockEnableScreenshots === true
                onToggled: (v) => {
                    Settings.set("dockEnableScreenshots", v);
                    Settings.set("dockUtilityWidgets", []);
                }
            }
        }

        FormRow {
            label: "Water intake tracker"
            description: "Daily hydration tracker and glass goal counter on the dock."
            FormToggle {
                checked: Settings.values.dockEnableWater === true
                onToggled: (v) => {
                    Settings.set("dockEnableWater", v);
                    Settings.set("dockUtilityWidgets", []);
                }
            }
        }

        FormRow {
            label: "Draw on screen (Live Annotate)"
            description: "On-screen drawing pen and annotation overlay over all apps."
            FormToggle {
                checked: Settings.values.dockEnableLiveDraw === true
                onToggled: (v) => {
                    Settings.set("dockEnableLiveDraw", v);
                    Settings.set("dockUtilityWidgets", []);
                }
            }
        }

        FormRow {
            label: "Add Widget (+) button on dock"
            description: "Show the (+) button at the end of the dock to open the widget catalogue sheet directly."
            FormToggle {
                checked: Settings.values.dockShowAddButton !== false
                onToggled: (v) => Settings.set("dockShowAddButton", v)
            }
        }

        FormRow {
            label: "Live sports scoreboard"
            description: "Display live match scores (EPL, NBA, F1, UCL) directly in the dock."
            FormToggle {
                checked: Settings.values.dockEnableSports !== false
                onToggled: (v) => Settings.set("dockEnableSports", v)
            }
        }

        FormRow {
            label: "Live window previews"
            description: "Hover over running apps to see a live window thumbnail preview card."
            FormToggle {
                checked: Settings.values.dockEnablePreviews !== false
                onToggled: (v) => Settings.set("dockEnablePreviews", v)
            }
        }

        FormRow {
            label: "Phone mirror widget"
            description: "Quick shortcut tile for KDE Connect / screen mirror."
            FormToggle {
                checked: Settings.values.dockEnablePhone === true
                onToggled: (v) => Settings.set("dockEnablePhone", v)
            }
        }

        FormRow {
            label: "Material burst pin button"
            description: "Show golden burst pin button at the start of the dock."
            FormToggle {
                checked: Settings.values.dockShowPinButton !== false
                onToggled: (v) => Settings.set("dockShowPinButton", v)
            }
        }

        FormRow {
            label: "App overview launcher"
            description: "Show 9-dot grid button to view and launch applications."
            FormToggle {
                checked: Settings.values.dockShowOverviewButton !== false
                onToggled: (v) => Settings.set("dockShowOverviewButton", v)
            }
        }

        FormRow {
            label: "Quick tools & utilities"
            description: "Access tile for clipboard, color picker, timers, and system monitor."
            FormToggle {
                checked: Settings.values.dockEnableUtilities !== false
                onToggled: (v) => Settings.set("dockEnableUtilities", v)
            }
        }

        FormRow {
            label: "macOS 3D Trash can"
            description: "Display authentic 3D macOS glass trash can at the end of the dock."
            divider: false
            FormToggle {
                checked: Settings.values.dockShowTrash !== false
                onToggled: (v) => Settings.set("dockShowTrash", v)
            }
        }
    }

    // ──────────────────── Section 4: Hover Magnification ────────────────────
    FormSection {
        Layout.fillWidth: true
        title: "Hover Magnification"

        FormRow {
            label: "Magnification"
            description: "Enlarge icons smoothly under cursor."
            FormToggle {
                checked: Settings.values.dockMagnify !== false
                onToggled: (v) => Settings.set("dockMagnify", v)
            }
        }

        FormRow {
            visible: Settings.dockMagnify
            label: "Magnification scale"
            description: "Maximum zoom level for the hovered icon."
            FormSlider {
                from: 1.10
                to: 1.80
                step: 0.05
                value: Settings.dockHoverScale
                valueText: Math.round(value * 100) + "%"
                onMoved: (v) => Settings.set("dockHoverScale", Math.round(v * 100) / 100)
            }
        }

        FormRow {
            visible: Settings.dockMagnify
            label: "Cascade wave effect"
            description: "Propagate magnification to neighboring icons."
            FormToggle {
                checked: Settings.values.dockCascadeScale !== false
                onToggled: (v) => Settings.set("dockCascadeScale", v)
            }
        }

        FormRow {
            visible: Settings.dockMagnify && Settings.dockStyle === "ii"
            label: "Magnification curve"
            description: "Mathematical profile for neighboring icon magnification scaling."
            divider: false
            FormSegmented {
                options: [
                    { value: "macOS", label: "macOS" },
                    { value: "linear", label: "Linear" },
                    { value: "parabolic", label: "Parabolic" }
                ]
                value: Settings.dockMagnificationCurve
                onSelected: (v) => Settings.set("dockMagnificationCurve", v)
            }
        }
    }

    // ──────────────────── Section 5: Visibility & Autohide ────────────────────
    FormSection {
        Layout.fillWidth: true
        title: "Visibility & Autohide"

        FormRow {
            label: "Dock Hiding Behavior"
            description: "Choose how and when the dock hides from view."
            FormSegmented {
                options: [
                    { value: "none", label: "Always Visible" },
                    { value: "autohide", label: "Auto Hide" },
                    { value: "always", label: "Always Hide" },
                    { value: "dodge", label: "Dodge Windows" }
                ]
                value: Settings.dockHideMode || "none"
                onSelected: (v) => {
                    Settings.set("dockHideMode", v);
                    Settings.set("dockAutohide", v === "autohide");
                    Settings.set("dockAlwaysHide", v === "always");
                    Settings.set("dockDodgeWindows", v === "dodge");
                }
            }
        }

        FormRow {
            label: "Automatically hide and show"
            description: "Slide dock off-screen when cursor leaves."
            FormToggle {
                checked: Settings.dockHideMode === "autohide" || Settings.values.dockAutohide === true
                onToggled: (v) => {
                    Settings.set("dockAutohide", v);
                    if (v) Settings.set("dockHideMode", "autohide");
                    else if (Settings.dockHideMode === "autohide") Settings.set("dockHideMode", "none");
                }
            }
        }

        FormRow {
            label: "Always hide"
            description: "Keep dock completely hidden off-screen at all times; reveal only on edge hover."
            FormToggle {
                checked: Settings.dockHideMode === "always" || Settings.values.dockAlwaysHide === true
                onToggled: (v) => {
                    Settings.set("dockAlwaysHide", v);
                    if (v) Settings.set("dockHideMode", "always");
                    else if (Settings.dockHideMode === "always") Settings.set("dockHideMode", "none");
                }
            }
        }

        FormRow {
            label: "Dodge windows (IntelliHide)"
            description: "Stay visible on desktop, automatically dodge off-screen when a window overlaps."
            FormToggle {
                checked: Settings.dockHideMode === "dodge" || Settings.values.dockDodgeWindows === true
                onToggled: (v) => {
                    Settings.set("dockDodgeWindows", v);
                    if (v) Settings.set("dockHideMode", "dodge");
                    else if (Settings.dockHideMode === "dodge") Settings.set("dockHideMode", "none");
                }
            }
        }

        FormRow {
            visible: Settings.dockHideMode !== "none"
            label: "Hide Delay"
            description: "Time to keep the dock visible after cursor leaves before sliding away."
            FormSlider {
                from: 500
                to: 3000
                step: 250
                value: Settings.dockAutohideDelay || 1000
                valueText: ((Settings.dockAutohideDelay || 1000) / 1000).toFixed(1) + " s"
                onMoved: (v) => Settings.set("dockAutohideDelay", v)
            }
        }

        FormRow {
            label: "Block hover in fullscreen"
            description: "Prevent dock from accidentally revealing when a game or video is fullscreen."
            divider: false
            FormToggle {
                checked: Settings.values.dockSmartAutohide !== false
                onToggled: (v) => Settings.set("dockSmartAutohide", v)
            }
        }
    }

    // ──────────────────── Section 6: Pinned Applications ────────────────────
    FormSection {
        Layout.fillWidth: true
        title: "Pinned Applications"
        footer: "Right-click any icon on the dock to pin/unpin, or manage pinned items below."

        Repeater {
            model: Settings.dockPinnedApps

            delegate: FormRow {
                required property string modelData
                required property int index

                readonly property var appMeta: DockService.lookupApp(modelData)

                label: (appMeta && appMeta.name) ? appMeta.name : modelData
                description: modelData

                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: removeArea.containsMouse ? Qt.rgba(1.0, 0.25, 0.25, 0.25) : Colors.fill
                    border.color: Colors.hairline

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: 11
                        color: removeArea.containsMouse ? "#ff453a" : Colors.secondaryLabel
                    }

                    MouseArea {
                        id: removeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            DockService.togglePin(modelData);
                        }
                    }
                }
            }
        }

        FormRow {
            label: "Pin Application"
            description: "Enter application desktop ID (e.g. kitty, chromium, zen, thunar)"
            divider: false

            Row {
                spacing: 8
                Rectangle {
                    width: 140
                    height: 28
                    radius: 6
                    color: Colors.fill
                    border.color: Colors.hairline

                    TextInput {
                        id: newAppInput
                        anchors.fill: parent
                        anchors.margins: 4
                        verticalAlignment: TextInput.AlignVCenter
                        color: Colors.label
                        font.pixelSize: 12
                        clip: true
                    }
                }

                Rectangle {
                    width: 48
                    height: 28
                    radius: 6
                    color: Atoll.accentColor || "#0a84ff"

                    Text {
                        anchors.centerIn: parent
                        text: "Add"
                        color: "#ffffff"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: addBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var val = newAppInput.text.trim();
                            if (val.length > 0) {
                                DockService.togglePin(val);
                                newAppInput.text = "";
                            }
                        }
                    }
                }
            }
        }
    }
}
