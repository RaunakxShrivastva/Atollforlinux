pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Persisted settings store for Atoll for Linux.
//
// Mirrors Atoll's Defaults keys (DynamicIsland/models/Constants.swift) so the
// Settings window can expose the same controls. Stored as JSON at
// $XDG_CONFIG_HOME/atoll/settings.json (falls back to ~/.config/atoll).
//
// `values` is reassigned on every write so bindings such as `Settings.values.foo`
// re-evaluate; named read-only aliases below give the island clean bindings.
QtObject {
    id: root

    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/atoll"
    readonly property string path: configDir + "/settings.json"

    signal changed(string key)
    signal openRequested(string tab)
    signal faceEnrollRequested(string name)
    readonly property bool ready: file.loaded

    function open(tab) {
        root.openRequested(tab || "dock");
    }

    property var values: root.defaults()

    function defaults() {
        return {
            // ---- General ----
            hideNotchInFullscreen: true,
            notchHideMode: "none",
            showNotchOnlyWhenMediaPlaying: false,
            enableMinimalisticUI: false,
            showMinimalisticBatteryIndicator: false,
            showBatteryPercentInside: true,
            showBatteryIndicator: true,
            menubarIcon: true,
            launchAtLogin: false,
            reduceMotion: "system",
            showOnAllDisplays: false,
            automaticallySwitchDisplay: true,
            hideDynamicIslandFromScreenCapture: false,
            preferredScreen: "",
            settingsIconInNotch: true,
            enableCaffeinate: false,
            showCaffeinateIcon: true,
            caffeinateDefaultDuration: "indefinite",
            caffeinateKeepsDisplayAwake: false,
            extendHoverArea: false,
            enableHaptics: true,
            openNotchOnHover: true,
            minimumHoverDuration: 0.3,
            openLastTabByDefault: false,
            externalDisplayStyle: "notch",
            hideNonNotchUntilHover: false,
            enableGestures: true,
            closeGestureEnabled: true,
            gestureSensitivity: 200,
            enableHorizontalMusicGestures: true,
            musicGestureBehavior: "track",
            reverseSwipeGestures: false,
            reverseScrollGestures: false,
            // ---- Notch System Design (Atoll vs Vorssaint) ----
            atollPinnedWidgets: "",
            sideWidgetsSide: "left",
            notchDesign: "vorssaint",
            vorssaintSilhouette: "capsule",
            vorssaintQuickButtons: "timer,explore",
            vorssaintSize: "spacious",
            vorssaintCustomWidth: 540,
            vorssaintCustomHeight: 480,
            vorssaintLiquidGlass: true,
            vorssaintOutlineEnabled: true,
            vorssaintOpenOnHover: true,
            vorssaintHoverDelay: 0.18,
            vorssaintCloseDelay: 0.35,
            vorssaintHoverExpands: true,
            vorssaintReturnHome: false,
            vorssaintHomeModule: "controls",
            vorssaintOpensActivity: true,
            vorssaintActiveModule: "music",
            vorssaintModuleOrder: "controls,mixer,music,agents,calendar,timer,system,captures,clipboard,files,downloads,camera,notifications,scratchpad,tools,watch",
            vorssaintHiddenModules: "",
            vorssaintMascotEnabled: true,
            vorssaintMascotStyle: "minimal",
            vorssaintMascotShape: "squircle",
            vorssaintMascotPalette: "pearl",
            vorssaintMascotHidesWhenIdle: false,
            vorssaintLiveEqualizer: true,
            vorssaintLyricsEnabled: true,
            vorssaintLowBatteryTint: true,
            vorssaintLowBatteryThreshold: 20,

            notchHeightMode: "matchRealNotchSize",
            notchHeight: 32,
            nonNotchHeightMode: "matchMenuBar",
            nonNotchHeight: 32,
            openNotchWidth: 640,
            closedNotchWidth: 150,
            customizePhysicalNotchWidth: false,

            // ---- Control Center (Shima-style) ----
            enableControlCenter: true,
            controlCenterAccent: "#e5b567",
            controlCenterShowSliders: true,
            controlCenterShowMedia: true,

            // ---- Appearance ----
            accentColor: "#0a84ff",
            enableShadow: true,
            cornerRadiusScaling: true,
            useModernCloseAnimation: true,
            lightingEffect: true,
            playerColorTinting: true,
            sliderColor: "white",
            useMusicVisualizer: true,
            visualizerBarCount: 4,
            enableWaveformScrubber: true,
            colorExtractionMode: "vibrant",
            showShuffleAndRepeat: true,
            showMediaOutputControl: true,
            musicControlSlots: ["shuffle", "trackBackward", "playPause", "trackForward", "repeatMode"],
            showEmojis: false,
            showMirror: false,
            mirrorShape: "rectangle",
            tileShowLabels: false,

            // ---- Media ----
            enableLyrics: false,
            pinLyricsWhenClosed: false,
            // Lyrics > "Highlight" (Atoll LyricHighlightStyle): sweep / gradient / solid.
            lyricHighlightStyle: "sweep",
            // Lyrics > "Keeps the current line under the closed notch": 1 / 3 / 5.
            pinnedLyricContext: 1,
            lyricsPanelWidth: 280,
            lyricsPanelOffset: 0,
            musicSource: "auto",
            musicSkipBehavior: "track",
            showStandardMediaControls: true,
            autoHideInactiveNotchMediaPlayer: true,
            enableSneakPeek: false,
            enableHeadphoneDetection: true,
            // Closed-notch content (Media > "Closed notch"): per-item toggles
            // for the collapsed pill, and notifications shown on the pill
            // instead of auto-expanding the notch.
            closedShowAlbumArt: true,
            closedShowTrackTitle: true,
            closedShowVisualizer: true,
            closedShowClock: true,
            closedShowTimer: true,
            closedNotchNotifications: true,
            sneakPeekStyles: "standard",
            showSneakPeekOnTrackChange: true,
            enableFullscreenMediaDetection: true,
            parallaxEffectIntensity: 6.0,
            waitInterval: 3,
            autoCloseNotch: true,

            // ---- Live Activities ----
            enableHUD: true,
            showCalendar: true,
            hideCompletedReminders: true,
            hideAllDayEvents: false,
            calendarPath: "~/.local/share/atoll/calendar.ics",
            calendarRightPane: "clock", // "clock" (large Rail clock) or "tasks" (event list)

            // ---- Lock Screen ----
            enableLockScreenMediaWidget: true,
            enableLockScreenWeatherWidget: true,
            enableLockScreenFocusWidget: true,
            enableLockScreenReminderWidget: true,
            enableLockScreenTimerWidget: true,
            lockScreenWeatherShowsLocation: true,
            lockScreenWeatherShowsSunrise: true,
            lockScreenWeatherShowsAQI: true,
            lockScreenWeatherTemperatureUnit: "matchingSystem",
            lockScreenWidgetAppearance: "dark",
            lockScreenGlassStyle: "liquid",
            lockScreenShowAppIcon: false,
            lockScreenPanelShowsBorder: false,
            lockScreenPanelUsesBlur: true,

            // ---- System: Controls (HUD & OSD) ----
            enableSystemHUD: true,
            enableVolumeHUD: true,
            enableBrightnessHUD: true,
            enableKeyboardBacklightHUD: true,
            enableCustomOSD: true,
            enableVerticalHUD: false,
            enableCircularHUD: false,

            // ---- System: Battery ----
            showPowerStatusNotifications: true,
            showChargingBatteryHUD: true,
            showLowBatteryHUD: true,
            showFullBatteryHUD: true,
            chargingBatteryHUDDuration: 2,
            lowBatteryHUDDuration: 6,
            fullBatteryHUDDuration: 4,

            // ---- Productivity: Timer / Calendar / Notes ----
            enableTimerFeature: true,
            timerDisplayMode: "tab",
            timerPresets: [
                { name: "Focus", duration: 1500, color: "#ff9f0a" },
                { name: "Break", duration: 300, color: "#30d158" },
                { name: "Deep Work", duration: 2700, color: "#bf5af2" }
            ],
            enableNotes: false,
            enableNotePinning: true,
            enableNoteSearch: false,
            enableNoteColorFiltering: false,
            enableCreateFromClipboard: true,
            enableNoteCharCount: true,

            // ---- Utilities ----
            enableClipboardManager: true,
            showClipboardIcon: true,
            // Keep the clipboard inside the island (a dedicated tab); upstream's
            // default is a separate floating panel window.
            clipboardDisplayMode: "notchTab",
            clipboardHistorySize: 3,
            persistClipboardHistory: true,
            enableColorPickerFeature: true,
            colorPickerDisplayMode: "popover",
            colorPickerFormat: "hex",
            colorHistorySize: 10,
            showColorFormats: true,
            showColorPickerIcon: true,
            enableShelf: true,
            shelfMaxItems: 12,
            enableDownloadsWidget: false,
            downloadsPath: "~/Downloads",

            // ---- Developer ----
            statsInterval: 1.0,
            statsShowCPU: true,
            statsShowMemory: true,
            statsShowGPU: true,
            statsShowNetwork: true,
            statsShowDisk: true,
            terminalShell: "bash",
            // Developer > Terminal. Atoll defaults this off.
            enableTerminalFeature: false,
            terminalEmulator: "auto",
            terminalQuickCommands: "htop, ls -la ~, df -h, sensors",
            // Stats > LLM Usage Monitor (Constants.swift). Off by default; adds
            // the "Usage" tab.
            enableLLMUsageFeature: false,
            enableClaudeProvider: true,
            enableCodexProvider: true,
            enableCursorProvider: true,
            enableAntigravityProvider: true,
            enableNewAPIProvider: false,

            // ---- Integrations ----
            enableExtensions: false,

            // ---- Native Dock (ii, Hyprland, Python) ----
            dockEnabled: true,
            dockStyle: "ii",
            dockIslands: true,
            dockPosition: "bottom",
            dockSize: 48,
            dockHoverScale: 1.35,
            dockMagnify: true,
            dockCascadeScale: true,
            dockHideMode: "dodge",
            dockAutohide: false,
            dockAlwaysHide: false,
            dockDodgeWindows: true,
            dockAutohideDelay: 1000,
            dockSmartAutohide: true,
            dockFloating: true,
            dockEdgeGap: 8,
            dockCornerRadius: 18,
            dockShowRunningIndicators: true,
            dockShowOnlyRunning: false,
            dockEnableMedia: true,
            dockEnableWeather: true,
            dockEnablePreviews: true,
            dockEnableClock: true,
            dockEnableBattery: true,
            dockEnableTasks: true,
            dockEnablePhone: false,
            dockEnableSports: true,
            dockEnableUtilities: true,
            dockShowTrash: true,
            dockShowLauncher: true,
            dockShapeMask: "Squircle",
            dockEnableShapeMask: true,
            dockDimInactiveIcons: false,
            dockMonochromeIcons: false,
            dockIslandSpacing: 8,
            dockIconSpacing: 6,
            dockShowDividers: true,
            dockShowPinButton: true,
            dockShowOverviewButton: true,
            dockShowNotificationBadges: true,
            dockShowAddButton: true,
            dockEnablePomodoro: true,
            dockEnableAiUsage: true,
            dockEnableDisk: true,
            dockEnableTimer: false,
            dockEnableStopwatch: false,
            dockEnableShelf: true,
            dockEnableScreenshots: false,
            dockEnableFiles: false,
            dockEnableTools: false,
            dockEnableWater: false,
            dockEnableLiveDraw: false,
            dockEnableConverter: false,
            dockEnableColorPicker: false,
            dockEnableClipboard: false,
            dockEnableNotes: true,
            dockEnableGithub: true,
            stickyNotes: [],
            dockUtilityWidgets: [],
            dockMagnificationCurve: "macOS",
            dockPlatterStyle: "mac",
            dockGlassOpacity: 0.65,
            dockShowSpecularBorder: true,
            dockShowDropShadow: true,
            dockIconTheme: "macos",
            dockColorTheme: "clear",
            dockPinnedApps: [
                "zen",
                "chromium",
                "kitty",
                "org.kde.dolphin",
                "antigravity"
            ],
            dockOrder: [],

            // ---- State ----
            lastTab: "HOME"
        };
    }

    function get(key) { return values[key]; }
    function has(key) { return values[key] !== undefined; }

    // Coercing readers. Each reads `values`, so any component binding that calls
    // one of these re-evaluates when the store is reassigned by `set()`.
    function num(key, fallback) {
        var v = Number(values[key]);
        return isFinite(v) ? v : fallback;
    }
    function str(key, fallback) {
        var v = values[key];
        return (typeof v === "string" && v.length > 0) ? v : fallback;
    }
    function any(key, fallback) {
        var v = values[key];
        return v === undefined || v === null ? fallback : v;
    }

    function set(key, value) {
        if (values[key] === value) return;
        var next = {};
        for (var k in values) next[k] = values[k];
        next[key] = value;
        values = next;
        changed(key);
        saveTimer.restart();
    }

    function toggle(key) { set(key, !values[key]); }

    function reset() {
        values = defaults();
        changed("*");
        saveTimer.restart();
    }

    function save() {
        file.setText(JSON.stringify(values, null, 2) + "\n");
    }

    // Accepts "#rrggbb" or a serialized QColor object ({r,g,b,a}) and returns a
    // hex string, so an older settings.json that stored a colour object still
    // loads (and is repaired to a string on the next save).
    function coerceColor(v) {
        if (typeof v === "string" && v.length > 0) return v;
        if (v && typeof v === "object" && v.r !== undefined) {
            function chan(x) {
                var n = Math.round(Math.max(0, Math.min(1, Number(x))) * 255);
                var s = n.toString(16);
                return s.length < 2 ? "0" + s : s;
            }
            return "#" + chan(v.r) + chan(v.g) + chan(v.b);
        }
        return "#0a84ff";
    }

    // Convenience bindings for the island.
    readonly property bool minimalisticUI: values.enableMinimalisticUI === true
    readonly property bool showBattery: values.showBatteryIndicator === true
    readonly property bool batteryPercentInside: values.showBatteryPercentInside === true
    readonly property bool showShadow: values.enableShadow === true
    readonly property bool lighting: values.lightingEffect === true
    readonly property bool tintArtByPlayer: values.playerColorTinting === true
    readonly property bool showCalendar: values.showCalendar === true
    readonly property string musicGestureBehavior: root.str("musicGestureBehavior", "track")
    readonly property string calendarPath: root.str("calendarPath", "~/.local/share/atoll/calendar.ics")
    readonly property int calendarUpcomingCount: root.num("calendarUpcomingCount", 5)
    readonly property string calendarRightPane: root.str("calendarRightPane", "clock")
    readonly property bool timerFeature: values.enableTimerFeature === true
    readonly property bool clipboardEnabled: values.enableClipboardManager === true
    // Clipboard placement (Utilities > Clipboard > "Display mode"), matching
    // Atoll's ClipboardDisplayMode:
    //   .popover      - dropdown attached to the header clipboard button
    //   .panel        - floating 380x480 panel window
    //   .separateTab  - merged into the Notes tab as a second pane
    //   .notchTab     - dedicated tab inside the notch
    // The legacy "tab" value falls back to the dedicated tab so an older
    // settings.json keeps working.
    readonly property string clipboardMode: {
        var raw = root.str("clipboardDisplayMode", "notchTab");
        if (raw === "popover" || raw === "panel" || raw === "notchTab") return raw;
        if (raw === "tab") return "notchTab";
        return "separateTab";
    }
    readonly property bool clipboardSplit: clipboardEnabled && clipboardMode === "separateTab"
    // True when the header shows a clipboard button of its own (every mode but
    // the merged Notes tab - Atoll does the same in DynamicIslandHeader).
    readonly property bool clipboardHasAction: clipboardEnabled && clipboardMode !== "separateTab"
    // Atoll's persistClipboardHistory: off keeps the history for the session
    // only. cliphist always writes its store, so "off" means the store is wiped
    // when the shell starts (nothing survives a restart).
    readonly property bool persistClipboard: values.persistClipboardHistory !== false
    readonly property bool notesEnabled: values.enableNotes === true
    // Notes sub-features (Atoll's enableNotePinning / Search / ColorFiltering /
    // CreateFromClipboard / NoteCharCount). They only matter with notes on.
    readonly property bool notePinning: notesEnabled && values.enableNotePinning !== false
    readonly property bool noteSearch: notesEnabled && values.enableNoteSearch === true
    readonly property bool noteColorFiltering: notesEnabled && values.enableNoteColorFiltering === true
    readonly property bool noteFromClipboard: notesEnabled && values.enableCreateFromClipboard !== false
    readonly property bool noteCharCount: notesEnabled && values.enableNoteCharCount !== false
    readonly property bool colorPickerEnabled: values.enableColorPickerFeature === true
    readonly property bool colorPickerIcon: colorPickerEnabled && values.showColorPickerIcon !== false
    readonly property bool colorFormats: values.showColorFormats !== false
    // ---- Vorssaint Notch Engine Properties ----
    readonly property string notchDesign: root.str("notchDesign", "vorssaint")
    readonly property string vorssaintSilhouette: root.str("vorssaintSilhouette", "capsule")
    readonly property string vorssaintSize: root.str("vorssaintSize", "spacious")
    readonly property real vorssaintCustomWidth: root.num("vorssaintCustomWidth", 540)
    readonly property real vorssaintCustomHeight: root.num("vorssaintCustomHeight", 480)
    property bool vorssaintExpanded: false
    function toggleVorssaintExpanded() { vorssaintExpanded = !vorssaintExpanded; }
    function setVorssaintExpanded(exp) { vorssaintExpanded = exp; }
    property bool vorssaintPinned: false
    function toggleVorssaintPinned() { vorssaintPinned = !vorssaintPinned; }
    function setVorssaintPinned(p) { vorssaintPinned = p; }

    property bool vorssaintShowingSections: false
    function toggleVorssaintSections() { vorssaintShowingSections = !vorssaintShowingSections; }
    function setVorssaintShowingSections(sec) { vorssaintShowingSections = sec; }

    readonly property bool vorssaintLiquidGlass: values.vorssaintLiquidGlass !== false
    readonly property bool vorssaintOutlineEnabled: values.vorssaintOutlineEnabled !== false
    readonly property bool vorssaintOpenOnHover: values.vorssaintOpenOnHover !== false
    readonly property real vorssaintHoverDelay: root.num("vorssaintHoverDelay", 0.18)
    readonly property real vorssaintCloseDelay: root.num("vorssaintCloseDelay", 0.35)
    readonly property bool vorssaintHoverExpands: values.vorssaintHoverExpands !== false
    readonly property bool vorssaintReturnHome: values.vorssaintReturnHome === true
    readonly property string vorssaintHomeModule: root.str("vorssaintHomeModule", "controls")
    readonly property bool vorssaintOpensActivity: values.vorssaintOpensActivity !== false
    property string vorssaintActiveModule: root.str("vorssaintActiveModule", "music")
    function setVorssaintActiveModule(mod) {
        vorssaintActiveModule = mod;
        set("vorssaintActiveModule", mod);
    }
    readonly property string vorssaintModuleOrder: root.str("vorssaintModuleOrder", "controls,mixer,music,agents,calendar,timer,system,captures,clipboard,files,downloads,camera,notifications,scratchpad,tools,watch")
    readonly property string vorssaintHiddenModules: root.str("vorssaintHiddenModules", "")
    readonly property bool vorssaintMascotEnabled: values.vorssaintMascotEnabled !== false
    readonly property string vorssaintMascotStyle: root.str("vorssaintMascotStyle", "minimal")
    readonly property string vorssaintMascotShape: root.str("vorssaintMascotShape", "squircle")
    readonly property string vorssaintMascotPalette: root.str("vorssaintMascotPalette", "pearl")
    readonly property bool vorssaintMascotHidesWhenIdle: values.vorssaintMascotHidesWhenIdle === true
    readonly property bool vorssaintLiveEqualizer: values.vorssaintLiveEqualizer !== false
    readonly property bool vorssaintLyricsEnabled: values.vorssaintLyricsEnabled !== false
    readonly property bool vorssaintLowBatteryTint: values.vorssaintLowBatteryTint !== false
    readonly property real vorssaintLowBatteryThreshold: root.num("vorssaintLowBatteryThreshold", 20)
    readonly property var vorssaintQuickButtons: {
        var raw = root.str("vorssaintQuickButtons", "timer,explore");
        return raw.split(",").map(function(s) { return s.trim(); }).filter(function(s) { return s.length > 0; });
    }
    function toggleQuickButton(modId) {
        if (!modId || modId === "explore") return;
        var list = vorssaintQuickButtons.slice();
        var idx = list.indexOf(modId);
        if (idx !== -1) {
            list.splice(idx, 1);
        } else {
            var expIdx = list.indexOf("explore");
            if (expIdx !== -1) {
                list.splice(expIdx, 0, modId);
            } else {
                list.push(modId);
            }
        }
        if (list.length > 4) list = list.slice(0, 4);
        set("vorssaintQuickButtons", list.join(","));
    }
    function isQuickButtonPinned(modId) {
        return vorssaintQuickButtons.indexOf(modId) !== -1;
    }

    readonly property var atollPinnedWidgets: {
        var raw = root.str("atollPinnedWidgets", "");
        return raw.split(",").map(function(s) { return s.trim(); }).filter(function(s) { return s.length > 0; });
    }
    function toggleAtollPinnedWidget(widgetId) {
        if (!widgetId) return;
        var list = atollPinnedWidgets.slice();
        var idx = list.indexOf(widgetId);
        if (idx !== -1) {
            list.splice(idx, 1);
        } else {
            list.push(widgetId);
        }
        set("atollPinnedWidgets", list.join(","));
    }
    function isAtollWidgetPinned(widgetId) {
        return atollPinnedWidgets.indexOf(widgetId) !== -1;
    }

    readonly property string sideWidgetsSide: root.str("sideWidgetsSide", "left")
    function toggleSideWidgetsSide() {
        set("sideWidgetsSide", sideWidgetsSide === "left" ? "right" : "left");
    }
    function setSideWidgetsSide(side) {
        if (side === "left" || side === "right") set("sideWidgetsSide", side);
    }
    function movePinnedWidget(fromIndex, toIndex) {
        var list = atollPinnedWidgets.slice();
        if (fromIndex < 0 || fromIndex >= list.length || toIndex < 0 || toIndex >= list.length) return;
        var item = list.splice(fromIndex, 1)[0];
        list.splice(toIndex, 0, item);
        set("atollPinnedWidgets", list.join(","));
    }

    readonly property string atollSectionsOrder: root.str("atollSectionsOrder", "")
    function saveSectionsOrder(orderList) {
        if (Array.isArray(orderList)) {
            set("atollSectionsOrder", orderList.join(","));
        }
    }

    readonly property bool settingsIcon: values.settingsIconInNotch === true
    readonly property bool showMirror: values.showMirror === true
    readonly property bool lyrics: values.enableLyrics === true
    readonly property bool pinLyricsWhenClosed: values.pinLyricsWhenClosed === true
    readonly property string lyricHighlightStyle: root.str("lyricHighlightStyle", "sweep")
    readonly property int pinnedLyricContext: Math.max(1, Math.round(root.num("pinnedLyricContext", 1)))
    readonly property real lyricsPanelWidth: root.num("lyricsPanelWidth", 280)
    readonly property real lyricsPanelOffset: root.num("lyricsPanelOffset", 0)
    readonly property bool shelf: values.enableShelf === true
    readonly property string accent: root.coerceColor(values.accentColor)
    readonly property var slots: values.musicControlSlots || []

    readonly property bool hideNotchInFullscreen: values.hideNotchInFullscreen !== false
    readonly property string notchHideMode: values.notchHideMode || "none"
    readonly property bool showNotchOnlyWhenMediaPlaying: values.showNotchOnlyWhenMediaPlaying === true

    // ---- Live geometry (General + Appearance > "Notch size") ----
    readonly property string displayStyle: root.str("externalDisplayStyle", "notch")
    readonly property bool hideNonNotchUntilHover: values.hideNonNotchUntilHover === true
    readonly property bool openOnHover: values.openNotchOnHover !== false
    readonly property real minHoverDuration: root.num("minimumHoverDuration", 0.3)
    readonly property real waitInterval: root.num("waitInterval", 3)
    readonly property bool autoCloseNotch: values.autoCloseNotch !== false
    readonly property bool openLastTab: values.openLastTabByDefault === true
    readonly property bool cornerRadiusScaling: values.cornerRadiusScaling !== false
    readonly property bool modernClose: values.useModernCloseAnimation !== false

    // ---- Control Center ----
    readonly property bool controlCenterEnabled: values.enableControlCenter !== false
    readonly property color controlCenterAccentColor: root.coerceColor(values.controlCenterAccent || "#e5b567")

    // ---- Reduce motion (Appearance > Reduce motion) ----
    // "system" follows the desktop preference (KDE AnimationDurationFactor /
    // GNOME enable-animations); "on"/"off" force it. When on, the island stops
    // moving spatially and dissolves instead (HIG: replace movement, keep fade).
    property bool systemReducedMotion: false
    readonly property bool reduceMotionEnabled: root.str("reduceMotion", "system") === "on"
        ? true
        : (root.str("reduceMotion", "system") === "off" ? false : root.systemReducedMotion)

    property Process reduceMotionProbe: Process {
        command: ["bash", "-c",
            "f=\$(kreadconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor 2>/dev/null); " +
            "if [ -n \"\$f\" ]; then [ \"\$f\" = \"0\" ] && echo reduce || echo animate; " +
            "else a=\$(gsettings get org.gnome.desktop.interface enable-animations 2>/dev/null); " +
            "[ \"\$a\" = \"false\" ] && echo reduce || echo animate; fi"]
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() === "reduce") root.systemReducedMotion = true;
                else if (line.trim() === "animate") root.systemReducedMotion = false;
            }
        }
        Component.onCompleted: running = true
    }
    readonly property bool extendHoverArea: values.extendHoverArea === true
    readonly property bool showOnAllDisplays: values.showOnAllDisplays === true
    readonly property bool autoSwitchDisplay: values.automaticallySwitchDisplay !== false
    readonly property string preferredScreen: root.str("preferredScreen", "")
    readonly property bool customizePhysicalNotchWidth: values.customizePhysicalNotchWidth === true
    readonly property real closedWidth: root.num("closedNotchWidth", 150)
    readonly property real openWidth: root.num("openNotchWidth", 640)
    readonly property string notchHeightMode: root.str("notchHeightMode", "matchRealNotchSize")
    readonly property real notchHeight: root.num("notchHeight", 32)
    readonly property string nonNotchHeightMode: root.str("nonNotchHeightMode", "matchMenuBar")
    readonly property real nonNotchHeight: root.num("nonNotchHeight", 32)

    // ---- Live media/appearance ----
    readonly property string sliderColor: root.str("sliderColor", "white")
    readonly property string colorExtractionMode: root.str("colorExtractionMode", "vibrant")
    readonly property bool musicVisualizer: values.useMusicVisualizer !== false
    // Closed-notch content toggles (Media > "Closed notch").
    readonly property bool closedShowAlbumArt: values.closedShowAlbumArt !== false
    readonly property bool closedShowTrackTitle: values.closedShowTrackTitle !== false
    readonly property bool closedShowVisualizer: values.closedShowVisualizer !== false
    readonly property bool closedShowClock: values.closedShowClock !== false
    readonly property bool closedShowTimer: values.closedShowTimer !== false
    readonly property bool closedNotchNotifications: values.closedNotchNotifications !== false
    readonly property int visualizerBarCount: Math.max(2, Math.min(8, root.num("visualizerBarCount", 4)))
    readonly property bool waveformScrubber: values.enableWaveformScrubber !== false
    readonly property bool shuffleAndRepeat: values.showShuffleAndRepeat !== false
    readonly property bool mediaOutputControl: values.showMediaOutputControl !== false
    readonly property bool standardMediaControls: values.showStandardMediaControls !== false
    readonly property bool autoHideInactiveMedia: values.autoHideInactiveNotchMediaPlayer !== false
    readonly property string musicSkipBehavior: root.str("musicSkipBehavior", "track")
    readonly property string musicSource: root.str("musicSource", "auto")
    readonly property real parallax: root.num("parallaxEffectIntensity", 6.0)
    readonly property bool sneakPeek: values.enableSneakPeek === true
    readonly property bool headphoneDetection: values.enableHeadphoneDetection !== false
    readonly property string sneakPeekStyle: root.str("sneakPeekStyles", "standard")
    readonly property bool sneakPeekOnTrackChange: values.showSneakPeekOnTrackChange !== false

    // ---- Live HUD / OSD (Controls) ----
    readonly property bool enableSystemHUD: values.enableSystemHUD !== false && values.enableHUD !== false
    readonly property bool enableVolumeHUD: values.enableVolumeHUD !== false
    readonly property bool enableBrightnessHUD: values.enableBrightnessHUD !== false
    readonly property bool enableKeyboardBacklightHUD: values.enableKeyboardBacklightHUD !== false
    readonly property bool enableCustomOSD: values.enableCustomOSD !== false
    readonly property bool verticalHUD: values.enableVerticalHUD === true
    readonly property bool circularHUD: values.enableCircularHUD === true

    // ---- Live stats/terminal ----
    readonly property real statsInterval: Math.max(0.25, root.num("statsInterval", 1.0))
    readonly property bool statsShowCPU: values.statsShowCPU !== false
    readonly property bool statsShowMemory: values.statsShowMemory !== false
    readonly property bool statsShowGPU: values.statsShowGPU !== false
    readonly property bool statsShowNetwork: values.statsShowNetwork !== false
    readonly property bool statsShowDisk: values.statsShowDisk !== false
    readonly property string terminalShell: root.str("terminalShell", "bash")
    readonly property bool terminalEnabled: values.enableTerminalFeature === true
    readonly property var terminalCommands: root.str("terminalQuickCommands", "")
        .split(",").map(function (c) { return c.trim(); })
        .filter(function (c) { return c !== ""; })

    // ---- LLM usage (Usage tab; Stats > LLM Usage Monitor) ----
    readonly property bool chatEnabled: values.enableAiChat !== false
    readonly property bool llmUsageEnabled: values.enableLLMUsageFeature === true

    // ---- MacShell Liquid Glass Top Bar, Control Center & Dock Shader ----
    readonly property bool macBarEnabled: values.enableMacBar !== false
    readonly property bool macBarNotifications: values.enableMacBarNotifications !== false
    readonly property bool dockLiquidGlass: values.dockLiquidGlass === true
    // ProviderID order (UsageProvider.swift). `key` is the Defaults key suffix.
    readonly property var llmProviders: [
        { id: "claude",      name: "Claude",      key: "enableClaudeProvider" },
        { id: "codex",       name: "Codex",       key: "enableCodexProvider" },
        { id: "cursor",      name: "Cursor",      key: "enableCursorProvider" },
        { id: "antigravity", name: "Antigravity", key: "enableAntigravityProvider" },
        { id: "newAPI",      name: "New API",     key: "enableNewAPIProvider" }
    ]
    function llmProviderEnabled(id) {
        var list = root.llmProviders;
        for (var i = 0; i < list.length; i++)
            if (list[i].id === id) return values[list[i].key] === true;
        return false;
    }
    readonly property var llmEnabledProviders: root.llmProviders
        .filter(function (p) { return root.llmProviderEnabled(p.id); })
        .map(function (p) { return p.id; })

    // ---- Native Dock ----
    readonly property bool dockEnabled: values.dockEnabled !== false
    readonly property string dockStyle: values.dockStyle || "ii"
    readonly property bool dockIslands: values.dockIslands === true
    readonly property string dockPosition: values.dockPosition || "bottom"
    readonly property int dockSize: values.dockSize || 48
    readonly property real dockHoverScale: values.dockHoverScale !== undefined ? values.dockHoverScale : 1.35
    readonly property bool dockMagnify: values.dockMagnify !== false
    readonly property bool dockCascadeScale: values.dockCascadeScale !== false
    readonly property string dockHideMode: values.dockHideMode || (values.dockAlwaysHide ? "always" : (values.dockDodgeWindows ? "dodge" : (values.dockAutohide ? "autohide" : "dodge")))
    readonly property bool dockAutohide: dockHideMode === "autohide" || values.dockAutohide === true
    readonly property bool dockAlwaysHide: dockHideMode === "always" || values.dockAlwaysHide === true
    readonly property bool dockDodgeWindows: dockHideMode === "dodge" || values.dockDodgeWindows === true
    readonly property int dockAutohideDelay: values.dockAutohideDelay !== undefined ? values.dockAutohideDelay : 1000
    readonly property bool dockSmartAutohide: values.dockSmartAutohide !== false
    readonly property bool dockFloating: values.dockFloating !== false
    readonly property int dockEdgeGap: values.dockEdgeGap !== undefined ? values.dockEdgeGap : 8
    readonly property int dockCornerRadius: values.dockCornerRadius !== undefined ? values.dockCornerRadius : 18
    readonly property bool dockShowRunningIndicators: values.dockShowRunningIndicators !== false
    readonly property bool dockShowOnlyRunning: values.dockShowOnlyRunning === true
    readonly property bool dockEnableMedia: values.dockEnableMedia !== false
    readonly property bool dockEnableWeather: values.dockEnableWeather === true
    readonly property bool dockEnablePreviews: values.dockEnablePreviews !== false
    readonly property bool dockEnableClock: values.dockEnableClock !== false
    readonly property bool dockEnableBattery: values.dockEnableBattery !== false
    readonly property bool dockEnableTasks: values.dockEnableTasks !== false
    readonly property bool dockEnablePhone: values.dockEnablePhone === true
    readonly property bool dockEnableSports: values.dockEnableSports !== false
    readonly property bool dockEnableUtilities: values.dockEnableUtilities !== false
    readonly property bool dockShowTrash: values.dockShowTrash !== false
    readonly property bool dockShowLauncher: values.dockShowLauncher !== false
    readonly property string dockShapeMask: values.dockShapeMask || "Squircle"
    readonly property bool dockEnableShapeMask: values.dockEnableShapeMask !== false
    readonly property bool dockDimInactiveIcons: values.dockDimInactiveIcons === true
    readonly property bool dockMonochromeIcons: values.dockMonochromeIcons === true
    readonly property int dockIslandSpacing: values.dockIslandSpacing !== undefined ? values.dockIslandSpacing : 8
    readonly property int dockIconSpacing: values.dockIconSpacing !== undefined ? values.dockIconSpacing : 6
    readonly property bool dockShowDividers: values.dockShowDividers !== false
    readonly property bool dockShowPinButton: values.dockShowPinButton !== false
    readonly property bool dockShowOverviewButton: values.dockShowOverviewButton !== false
    readonly property bool dockShowNotificationBadges: values.dockShowNotificationBadges !== false
    readonly property bool dockShowAddButton: values.dockShowAddButton !== false
    readonly property bool dockEnablePomodoro: values.dockEnablePomodoro === true
    readonly property bool dockEnableAiUsage: values.dockEnableAiUsage === true
    readonly property bool dockEnableDisk: values.dockEnableDisk === true
    readonly property bool dockEnableTimer: values.dockEnableTimer === true
    readonly property bool dockEnableStopwatch: values.dockEnableStopwatch === true
    readonly property bool dockEnableShelf: values.dockEnableShelf !== false
    readonly property bool dockEnableScreenshots: values.dockEnableScreenshots === true
    readonly property bool dockEnableFiles: values.dockEnableFiles === true
    readonly property bool dockEnableTools: values.dockEnableTools === true
    readonly property bool dockEnableWater: values.dockEnableWater === true
    readonly property bool dockEnableLiveDraw: values.dockEnableLiveDraw === true
    readonly property bool dockEnableConverter: values.dockEnableConverter === true
    readonly property bool dockEnableColorPicker: values.dockEnableColorPicker === true
    readonly property bool dockEnableClipboard: values.dockEnableClipboard === true
    readonly property bool dockEnableNotes: values.dockEnableNotes !== false
    readonly property bool dockEnableGithub: values.dockEnableGithub !== false
    readonly property var stickyNotes: values.stickyNotes || []
    readonly property var dockUtilityWidgets: values.dockUtilityWidgets || []
    readonly property string dockMagnificationCurve: values.dockMagnificationCurve || "macOS"
    readonly property string dockPlatterStyle: values.dockPlatterStyle || "mac"
    readonly property real dockGlassOpacity: values.dockGlassOpacity !== undefined ? values.dockGlassOpacity : 0.65
    readonly property bool dockShowSpecularBorder: values.dockShowSpecularBorder !== false
    readonly property bool dockShowDropShadow: values.dockShowDropShadow !== false
    readonly property string dockIconTheme: values.dockIconTheme || "macos"
    readonly property string dockColorTheme: values.dockColorTheme || "clear"
    readonly property var dockPinnedApps: values.dockPinnedApps || ["zen", "chromium", "kitty", "org.kde.dolphin", "antigravity"]
    readonly property var dockOrder: values.dockOrder || []

    property FileView file: FileView {
        path: root.path
        atomicWrites: true
        watchChanges: false
        onLoaded: {
            try {
                var parsed = JSON.parse(root.file.text());
                if (parsed && typeof parsed === "object") {
                    var merged = root.defaults();
                    for (var k in parsed) if (merged[k] !== undefined || parsed[k] !== null) merged[k] = parsed[k];
                    root.values = merged;
                }
            } catch (e) {
                // Corrupt file: keep defaults, don't clobber the user's file.
            }
        }
        onLoadFailed: function (error) {
            // Missing file is normal on first run; defaults stand.
        }
    }

    property Timer saveTimer: Timer {
        interval: 250
        onTriggered: root.save()
    }

    property Process mkdir: Process {
        command: ["mkdir", "-p", root.configDir]
    }

    Component.onCompleted: mkdir.running = true
}
