import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../theme"
import "../services"
import "../qml/overlay" as GlanceOverlay
import "lyrics.js" as Lyrics

// The island itself. Geometry and shape come from Atoll's own spec (theme/Atoll.qml).
//
// presentation "island" (default): floating Dynamic Island pill for displays
//   without a physical notch (radius 16 -> 24, floats Atoll.islandTopOffset below
//   the top edge).
// presentation "notch": the wide top-anchored panel that replaces a real macOS
//   notch (640x200, radii top19/bottom24).
// presentation "menuBar": the same top-anchored panel, but flush with the top
//   edge (square top corners) and closed at the menu-bar height, so it reads as
//   a dropdown from the system bar rather than a cutout below it.
Item {
    id: root

    // Active modes: "COMPACT", "EXPANDED"
    property string mode: "COMPACT"
    property string presentation: "island"
    property string activeTab: root.sanitizeTab(Settings.openLastTab ? Settings.str("lastTab", "HOME") : "HOME") // HOME, SHELF, TIMER, STATS, NOTES, CLIPBOARD, DOWNLOADS
    property bool shadowsEnabled: Settings.showShadow
    // Atoll's extras menu (the header's "…" button).
    property bool extrasOpen: false
    property bool galleryOpen: false
    property string previousTab: "HOME"
    property bool mediaOnlyMode: false
    property bool mediaLyricsOpen: false
    property bool faceEnrollOpen: false
    property string faceEnrollName: "User"
    signal faceEnrollCompleted()

    // Glance Face ID state: "idle" | "scanning" | "success" | "failed" | "paused_untrusted_place"
    property string faceIdState: "idle"
    property bool lockScreenActive: false
    onLockScreenActiveChanged: if (lockScreenActive) { root.mode = "COMPACT"; hoverTimer.stop(); }
    property string faceIdStyle: Settings.str("glanceUnlockStyle", "original")
    readonly property bool faceIdActive: faceIdState !== "idle"
    readonly property bool faceIdBigSquare: faceIdActive && !expanded && faceIdStyle === "original" && faceIdState !== "paused_untrusted_place"
    property real faceIdShakeX: 0
    onFaceIdStateChanged: {
        if (faceIdState === "failed") faceIdShakeAnim.restart();
    }
    SequentialAnimation {
        id: faceIdShakeAnim
        NumberAnimation { target: root; property: "faceIdShakeX"; to: 10; duration: 55; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "faceIdShakeX"; to: -10; duration: 65; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "faceIdShakeX"; to: 7; duration: 60; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "faceIdShakeX"; to: -7; duration: 60; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "faceIdShakeX"; to: 3; duration: 55; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "faceIdShakeX"; to: 0; duration: 80; easing.type: Easing.OutCubic }
    }

    // Raised by the header gear capsule; the shell opens the Settings window.
    signal settingsRequested()

    // Raised by the header eyedropper in "panel" mode; the shell toggles the
    // floating colour-picker panel. "popover" mode draws in the island instead.
    signal colorPickerPanelRequested()
    property bool colorPopoverOpen: false

    // Raised by the header clipboard button in "panel" mode; the shell toggles
    // the floating clipboard panel. "popover" mode draws in the island instead.
    signal clipboardPanelRequested()
    property bool clipboardPopoverOpen: false

    // Clipboard placement: only "notchTab" gets its own tab; "separateTab" merges
    // it into the Notes tab (see Atoll's TabSelectionView).
    readonly property bool hasDedicatedClipboardTab:
        Settings.clipboardEnabled && Settings.clipboardMode === "notchTab"

    // True while something in the island needs the keyboard (the clipboard
    // popover's search field, the notes editor, the terminal's command
    // input); shell.qml then lets the island take focus on demand.
    readonly property bool wantsKeyboard:
        root.clipboardPopoverOpen || notesClipboard.wantsKeyboard
        || (root.expanded && root.activeTab === "CHAT" && Settings.chatEnabled)
        || (root.expanded && root.activeTab === "TERMINAL" && Settings.terminalEnabled)
        || (root.expanded && root.activeTab === "SNIPPETS" && tabSnippetsLoader.item && tabSnippetsLoader.item.wantsKeyboard)
        || (root.expanded && root.activeTab === "SCRATCHPAD" && tabScratchpadLoader.item && tabScratchpadLoader.item.wantsKeyboard)
        || (root.expanded && root.activeTab === "TELEPROMPTER" && tabTeleprompterLoader.item && tabTeleprompterLoader.item.wantsKeyboard)
        || (root.expanded && root.activeTab === "SECTIONS" && tabSections.searchHasFocus)

    // Tabs that no longer exist (or that live elsewhere now) fall back.
    function sanitizeTab(tab) {
        if (tab === "CALENDAR") return "HOME";
        if (tab === "CHAT" && !Settings.chatEnabled) return "HOME";
        if (tab === "CONTROLS" && !Settings.controlCenterEnabled) return "HOME";
        if (tab === "CLIPBOARD" && !hasDedicatedClipboardTab) return "NOTES";
        if (tab === "TERMINAL" && !Settings.terminalEnabled) return "HOME";
        if (tab === "USAGE" && !Settings.llmUsageEnabled) return "HOME";
        if (tab === "SNIPPETS" && !Settings.snippetsEnabled) return "HOME";
        if (tab === "SCRATCHPAD" && !Settings.scratchpadEnabled) return "HOME";
        if (tab === "TELEPROMPTER" && !Settings.teleprompterEnabled) return "HOME";
        return tab;
    }

    // Tab crossfade geometry: each tab's slide direction is its position
    // relative to the active one (outgoing exits opposite the incoming).
    readonly property var tabOrder: ({
        "HOME": 0, "CHAT": 1, "CONTROLS": 2, "SHELF": 3, "TERMINAL": 4, "STATS": 5, "USAGE": 6,
        "TIMER": 7, "NOTES": 8, "CLIPBOARD": 9, "DOWNLOADS": 10, "SNIPPETS": 11, "SCRATCHPAD": 12, "TELEPROMPTER": 13, "SECTIONS": 14
    })
    function tabRel(tab) {
        var a = root.tabOrder[root.activeTab];
        var b = root.tabOrder[tab];
        if (a === undefined || b === undefined) return 0;
        return Math.max(-1, Math.min(1, b - a));
    }

    function switchTabByOffset(delta) {
        if (!headerBar || !headerBar.visibleTabs || headerBar.visibleTabs.length <= 1) return;
        var tabs = headerBar.visibleTabs;
        var currentIdx = -1;
        for (var i = 0; i < tabs.length; i++) {
            if (tabs[i].id === root.activeTab) {
                currentIdx = i;
                break;
            }
        }
        if (currentIdx < 0) currentIdx = 0;
        var newIdx = (currentIdx + delta) % tabs.length;
        if (newIdx < 0) newIdx += tabs.length;

        root.extrasOpen = false;
        root.galleryOpen = false;
        root.colorPopoverOpen = false;
        root.clipboardPopoverOpen = false;
        root.activeTab = tabs[newIdx].id;
    }

    readonly property bool expanded: mode !== "COMPACT"
    readonly property bool island: presentation === "island"
    readonly property bool menuBar: presentation === "menuBar"

    // Dismiss the extras menu, the colour popover and the clipboard popover
    // whenever the island closes.
    onExpandedChanged: {
        if (!expanded) {
            mediaOnlyMode = false;
            extrasOpen = false;
            galleryOpen = false;
            colorPopoverOpen = false;
            clipboardPopoverOpen = false;
        }
    }

    // "Open last tab by default" (General > Behaviour): remember every switch.
    onActiveTabChanged: {
        if (activeTab !== "SECTIONS") {
            previousTab = activeTab;
            if (Settings.openLastTab) Settings.set("lastTab", activeTab);
        }
    }

    // ---- Morph driver ----
    // Every geometric and content property below is derived from this single
    // spring (0 = compact pill, 1 = expanded card), so the silhouette, its
    // radii and the content all move in lockstep and retarget from the current
    // velocity when interrupted -- Atoll's feel.
    Spring {
        id: morph
        target: root.expanded ? 1 : 0
        // "Modern close animation" (Appearance): off = a quick, near-linear
        // collapse instead of the springy morph.
        // Reduce motion (Appearance): the shape stops travelling and the change
        // becomes an instant swap cross-faded by the Behaviors below, which is
        // what the HIG asks for (replace movement, keep the dissolve).
        response: Settings.reduceMotionEnabled ? 0.001
                  : (Settings.modernClose
                     ? (root.island ? Motion.morphResponseIsland : Motion.morphResponseNotch)
                     : 0.16)
        dampingFraction: Settings.reduceMotionEnabled ? 1.0
                         : (Settings.modernClose
                            ? (root.island ? Motion.morphDampingIsland : Motion.morphDampingNotch)
                            : 1.0)
    }

    readonly property real p: morph.value
    // Content is cross-faded inside the same spring: it starts once the shape
    // has begun opening and finishes just before the shape settles.
    property real contentProgress: Math.max(0, Math.min(1, (p - 0.18) / 0.68))
    property real compactProgress: Math.max(0, Math.min(1, 1 - p * 1.7))
    // With reduce motion the geometry jumps, so these carry the transition as a
    // plain fade.
    Behavior on contentProgress {
        enabled: Settings.reduceMotionEnabled
        NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic }
    }
    Behavior on compactProgress {
        enabled: Settings.reduceMotionEnabled
        NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic }
    }

    // Collapsed size. The media strip is wider than the idle pill (art +
    // title/artist + waveform), so the closed pill grows while a track is up.
    // Heights honour Appearance > "Notch size" (notch mode) / "Non-notch size".
    readonly property real compactBaseHeight: (island || menuBar)
        ? (Settings.nonNotchHeightMode === "custom" ? Settings.nonNotchHeight : Atoll.closedHeight)
        : (Settings.notchHeightMode === "custom" ? Settings.notchHeight : Atoll.closedHeight)

    // ---- Lyrics (side panel / inline line) and the camera mirror ----
    readonly property bool cameraAvailable: mediaDevices.videoInputs.length > 0
    // MusicManager's hasActiveSession gate, expressed with the MPRIS state.
    readonly property bool mediaSession: mprisService.hasMedia
    // SideLyricsLayout applies only while the calendar is not sharing the row.
    readonly property bool sideLyricsActive: Settings.lyrics && !Settings.minimalisticUI
        && !Settings.showCalendar && Settings.standardMediaControls
        && (!Settings.autoHideInactiveMedia || root.mediaSession) && root.mediaSession
    readonly property bool mirrorActive: Settings.showMirror && root.cameraAvailable && root.expanded

    // sideLyricsRequiredNotchWidth(): player floor + panel + spacing + offset +
    // optional mirror + the combined inset.
    readonly property real sideLyricsRequiredWidth: {
        if (!root.sideLyricsActive) return 0;
        var panel = Math.max(0, Settings.lyricsPanelWidth);
        var offset = Math.abs(Settings.lyricsPanelOffset);
        var mirror = (Settings.showMirror && root.cameraAvailable)
            ? Atoll.sideLyricsMinMirrorWidth + Atoll.sideLyricsSpacing : 0;
        return Atoll.sideLyricsMinPlayerWidth + panel + Atoll.sideLyricsSpacing
               + offset + mirror + Atoll.sideLyricsCombinedInset;
    }

    // ---- Pinned lyrics under the closed notch ----
    readonly property bool pinnedEligible: !root.lockScreenActive && Settings.lyrics && Settings.pinLyricsWhenClosed
        && !root.expanded && !root.hudActive && root.mediaSession
    readonly property var pinnedSlotList: root.pinnedEligible
        ? lyricsService.pinnedSlots(Settings.pinnedLyricContext) : []
    readonly property real pinnedReserve: Lyrics.pinnedReservedHeight(
        root.pinnedEligible, lyricsService.availability, Settings.pinnedLyricContext,
        Atoll.pinnedLyricsRowHeight, Atoll.pinnedLyricsGap)
    readonly property int pinnedContext: Settings.pinnedLyricContext

    // The reserved strip collapses as the notch opens, so the shape does not
    // jump when the pin becomes ineligible.
    readonly property real pinnedShownHeight: root.pinnedReserve * root.compactProgress
    readonly property real compactHeightTarget: root.faceIdBigSquare ? 196
        : ((root.hudActive && Settings.verticalHUD)
            ? Math.max(root.compactBaseHeight, hud.implicitHeight + 14)
            : (root.compactBaseHeight + root.pinnedShownHeight))
    property real compactHeight: compactHeightTarget
    Behavior on compactHeight {
        enabled: !Settings.reduceMotionEnabled
        NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic }
    }
    // "Customise physical notch width" gates whether a notched display honours
    // the custom closed width; the floating pill always does.
    readonly property real compactBaseWidth: (island || Settings.customizePhysicalNotchWidth)
        ? Settings.closedWidth : Atoll.closedWidth
    // Closed-notch width follows the content on the pill (media strip,
    // notification takeover, idle clock/battery) instead of a fixed size:
    // at least the base width, growing with the pill's own implicit width,
    // capped so a long notification never eats the screen. An animated
    // property (rather than the raw target) lets the notch morph smoothly
    // when content appears or leaves.
    readonly property real compactWidthTarget: {
        if (root.faceIdActive && !root.expanded) {
            return root.faceIdBigSquare ? 216 : Math.max(compactBaseWidth, faceIdIndicator.implicitWidth + 32);
        }
        if (root.lockScreenActive && !root.expanded) {
            return compactBaseWidth;
        }
        if (root.hudActive) {
            return Math.max(compactBaseWidth, hud.implicitWidth + 32);
        }
        var base = compactBaseWidth;
        var content = compactPill.implicitWidth + 28;
        if (content <= base) return base;
        return Math.min(content, 460);
    }
    property real compactWidth: compactWidthTarget
    Behavior on compactWidth {
        enabled: !Settings.reduceMotionEnabled
        NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic }
    }

    // Per-tab content heights live in the spec so the harness stays in sync.
    readonly property real contentHeight: Atoll.tabContentHeight(activeTab)

    readonly property real headerHeight: (root.mediaOnlyMode || root.activeTab === "CONTROLS" || root.activeTab === "SECTIONS") ? 0 : (Atoll.headerButton + Atoll.headerPadding * 2)
    // Atoll grows the open notch with the number of enabled tabs
    // (recommendedMinimumNotchWidth: >=6 -> 770, >=5 -> 690, else 640).
    readonly property real tabMinWidth: headerBar.visibleTabs.length >= 6 ? Atoll.notchOpenMinWidth6
                                        : headerBar.visibleTabs.length >= 5 ? Atoll.notchOpenMinWidth5
                                        : Atoll.notchOpenMinWidthFew
    // Open width: Settings > "Open width" (minimalistic mode uses Atoll's 420),
    // but never narrower than the header strip needs or the tab count asks for.
    readonly property real openWidth: {
        if (root.faceEnrollOpen) return 356;
        if (root.mediaOnlyMode) return 430;
        if (root.activeTab === "SECTIONS") {
            return Math.max(620, Settings.openWidth);
        }
        if (root.activeTab === "CONTROLS") {
            return Math.max(640, Settings.openWidth);
        }
        if (root.activeTab === "TIMER") {
            return 500;
        }
        if (root.activeTab === "SHELF") {
            return 600;
        }
        if (root.activeTab === "NOTES" || root.activeTab === "CLIPBOARD") {
            return 530;
        }
        if (root.activeTab === "USAGE") {
            return Math.max(760, Settings.openWidth);
        }
        if (root.activeTab === "CHAT") {
            return Math.max(580, Settings.openWidth);
        }
        return Math.max(
            Math.max(Settings.minimalisticUI ? Atoll.islandOpenWidth : Settings.openWidth,
                     island ? 0 : tabMinWidth),
            headerBar.implicitWidth + Atoll.headerPadding * 2,
            root.sideLyricsRequiredWidth);
    }

    // Atoll uses a fixed 200 in notch mode, but our widgets are taller than
    // Atoll's bespoke views, so grow to fit rather than clip.
    readonly property real openHeight: {
        if (root.faceEnrollOpen) return 400;
        if (root.mediaOnlyMode) return root.mediaLyricsOpen ? 440 : 186;
        if (root.activeTab === "TIMER") {
            return headerHeight + 125 + Atoll.headerPadding;
        }
        if (root.activeTab === "CHAT") {
            return headerHeight + 310 + Atoll.headerPadding;
        }
        return Math.max(
            island ? Atoll.islandOpenHeight : Atoll.notchOpenHeight,
            headerHeight + contentHeight + Atoll.headerPadding);
    }

    property real animatedOpenWidth: openWidth
    Behavior on animatedOpenWidth {
        NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic }
    }
    readonly property real bodyWidth: compactWidth + (animatedOpenWidth - compactWidth) * p

    property real animatedOpenHeight: openHeight
    Behavior on animatedOpenHeight {
        NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic }
    }
    readonly property real bodyHeight: compactHeight + (animatedOpenHeight - compactHeight) * p

    implicitWidth: bodyWidth
    implicitHeight: bodyHeight
    width: implicitWidth
    height: implicitHeight
    transform: Translate { x: root.faceIdShakeX }

    // In notch mode the shape insets its side walls by topRadius, so content is
    // inset to match; the pill fills edge-to-edge.
    // The menu-bar style is flush with the top edge, so its top corners stay
    // square while the bottom keeps the notch radii.
    readonly property real closedTopRadius: root.menuBar ? 0
        : (island ? Atoll.islandClosedRadius : Atoll.notchClosedTopRadius)
    readonly property real openTopRadius: root.menuBar ? 0
        : (island ? Atoll.islandOpenRadius : Atoll.notchOpenTopRadius)
    readonly property real closedBottomRadius: root.faceIdBigSquare ? 48 : (island ? Atoll.islandClosedRadius : Atoll.notchClosedBottomRadius)
    readonly property real openBottomRadius: island ? Atoll.islandOpenRadius : Atoll.notchOpenBottomRadius

    // "Scale corner radius" (Appearance): when off the radius stays at the
    // closed value and does not grow with the expansion.
    readonly property real topRadius: Settings.cornerRadiusScaling
        ? closedTopRadius + (openTopRadius - closedTopRadius) * p : closedTopRadius
    readonly property real bottomRadius: Settings.cornerRadiusScaling
        ? closedBottomRadius + (openBottomRadius - closedBottomRadius) * p : closedBottomRadius

    readonly property real sideInset: island ? 0 : topRadius

    // "Hide non-notch until hover" (General > Displays): the floating pill is
    // fully hidden (shape and content) while idle, like an auto-hiding bar.
    readonly property bool restHidden: Settings.hideNonNotchUntilHover && island
        && !expanded && !root.pointerInNotch

    // ---- Silhouette (solid black, per Atoll) ----
    NotchShape {
        id: notchShape
        anchors.fill: parent
        visible: !root.island
        fillColor: Colors.black
        topRadius: root.topRadius
        bottomRadius: root.bottomRadius
    }

    PillShape {
        id: pillShape
        anchors.fill: parent
        visible: root.island && !root.restHidden
        fillColor: Colors.black
        radius: root.topRadius
    }

    // Content masks: the silhouette itself, kept as a hidden texture so the
    // content below can be masked to it. A plain rectangular clip let glows
    // (the album-art blur) spill past the bottom curves and hard-cut as a
    // sharp blurry edge against the desktop.
    NotchShape {
        id: contentMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        fillColor: "white"
        topRadius: root.topRadius
        bottomRadius: root.bottomRadius
    }

    PillShape {
        id: contentMaskPill
        anchors.fill: parent
        visible: false
        layer.enabled: true
        fillColor: "white"
        radius: root.topRadius
    }

    MultiEffect {
        source: notchShape
        anchors.fill: notchShape
        visible: !root.island && root.shadowsEnabled
        shadowEnabled: root.shadowsEnabled
        shadowColor: "#000000"
        shadowOpacity: 0.5
        shadowBlur: 0.9
        shadowVerticalOffset: 8
        blurMax: 48
    }

    MultiEffect {
        source: pillShape
        anchors.fill: pillShape
        visible: root.island && root.shadowsEnabled
        shadowEnabled: root.shadowsEnabled
        shadowColor: "#000000"
        shadowOpacity: 0.5
        shadowBlur: 0.9
        shadowVerticalOffset: 8
        blurMax: 48
    }

    // ---- Services ----
    MPRISService { id: mprisService }
    MediaDevices { id: mediaDevices }
    LyricsService {
        id: lyricsService
        trackTitle: mprisService.trackTitle
        trackArtist: mprisService.trackArtist
        position: mprisService.position
        duration: mprisService.length
        isPlaying: mprisService.isPlaying
        enabled: Settings.lyrics
    }
    SystemMonitorService {
        id: sysService
        // Developer > Stats: poll interval.
        intervalMs: Settings.statsInterval * 1000
    }
    NotificationService {
        id: notifService
        onNewNotification: {
            // Media > "Closed notch" > notifications on the closed pill:
            // never force the notch open; the compact pill takes over and
            // morphs to the notification's width (CompactPill.notifActive).
            // With the setting off, Atoll's original behaviour: expand into
            // the Clipboard tab where the notification is rendered in full.
            if (root.lockScreenActive || Settings.closedNotchNotifications) return;
            root.mode = "EXPANDED";
            root.activeTab = "CLIPBOARD";
        }
    }
    TimerService { id: timerService }
    CalendarService {
        id: calendar
        path: Settings.calendarPath
        hideAllDay: Settings.values.hideAllDayEvents === true
        hideCompleted: Settings.values.hideCompletedReminders === true
        limit: Settings.calendarUpcomingCount
    }
    DownloadsService {
        id: downloads
        dir: Settings.str("downloadsPath", "~/Downloads")
        maxItems: Math.max(1, Settings.num("shelfMaxItems", 12))
    }
    NotesService { id: notes }
    AudioService {
        id: audio
        onInternalVolumeChange: {
            if (Settings.enableSystemHUD && Settings.enableVolumeHUD)
                root.showHud("volume", audio.muted ? 0 : audio.volume);
        }
        onExternalVolumeChange: {
            // "Custom OSD" takes over the desktop's own on-screen display by
            // reacting to changes made anywhere, not just here.
            if (Settings.enableSystemHUD && Settings.enableVolumeHUD
                && Settings.enableCustomOSD)
                root.showHud("volume", audio.muted ? 0 : audio.volume);
        }
    }
    BrightnessService {
        id: brightness
        onInternalBrightnessChange: {
            if (Settings.enableSystemHUD && Settings.enableBrightnessHUD)
                root.showHud("brightness", brightness.brightness);
        }
        onExternalBrightnessChange: {
            if (Settings.enableSystemHUD && Settings.enableBrightnessHUD
                && Settings.enableCustomOSD)
                root.showHud("brightness", brightness.brightness);
        }
        onInternalKbdChange: {
            if (Settings.enableSystemHUD && Settings.enableKeyboardBacklightHUD)
                root.showHud("keyboard", brightness.kbdBrightness);
        }
        onExternalKbdChange: {
            if (Settings.enableSystemHUD && Settings.enableKeyboardBacklightHUD
                && Settings.enableCustomOSD)
                root.showHud("keyboard", brightness.kbdBrightness);
        }
    }
    CaffeinateService {
        id: caffeinate
        keepDisplayAwake: Settings.values.caffeinateKeepsDisplayAwake === true
        duration: Settings.values.caffeinateDefaultDuration === undefined
                  ? "indefinite" : String(Settings.values.caffeinateDefaultDuration)
    }

    // ---- HUD (Controls > System HUD) ----
    property string hudKind: "volume"
    property real hudValue: 0.0
    property bool hudActive: false
    property string hudColorText: ""
    property color hudColor: Colors.white

    function showHud(kind, value, seconds) {
        root.hudKind = kind;
        root.hudValue = value;
        root.hudActive = true;
        hudTimer.interval = (seconds !== undefined && seconds > 0 ? seconds * 1000 : 1600);
        hudTimer.restart();
    }

    Timer {
        id: hudTimer
        interval: 1600
        repeat: false
        onTriggered: root.hudActive = false
    }

    // File drags anywhere over the notch open it on the Shelf so the drop has
    // somewhere to land. Drops inside the shelf itself are handled by the
    // shelf's own DropAreas (share tile / chip panel); anything else (header,
    // margins) lands as chips here. Leaving or dropping arms the usual
    // collapse timer so a drag doesn't strand the notch open.
    DropArea {
        anchors.fill: parent
        onEntered: {
            collapseTimer.stop();
            root.activeTab = "SHELF";
            root.mode = "EXPANDED";
        }
        onExited: if (!root.pointerInNotch && !root.wantsKeyboard) collapseTimer.restart()
        onDropped: drop => {
            var paths = shelfView.pathsFromDrop(drop);
            if (paths && paths.length > 0) {
                shelfView.addPaths(paths);
            }
            if (!root.pointerInNotch && !root.wantsKeyboard) collapseTimer.restart();
        }
    }

    // Ancestor HoverHandler on root so child MouseAreas / Controls (e.g. Notes
    // cards, TextField, TextArea) never steal hover from the notch.
    HoverHandler {
        id: rootHover
    }

    readonly property bool pointerInNotch: notchHover.hovered || rootHover.hovered
    onPointerInNotchChanged: {
        if (pointerInNotch) {
            collapseTimer.stop();
            if (!root.expanded && Settings.openOnHover) hoverOpenTimer.restart();
        } else if (!quickAccessHover.hovered && !bridgeHover.hovered) {
            hoverOpenTimer.stop();
            if (!root.wantsKeyboard) collapseTimer.restart();
        }
    }
    onWantsKeyboardChanged: {
        if (wantsKeyboard) {
            collapseTimer.stop();
        } else if (root.expanded && !root.pointerInNotch && !quickAccessHover.hovered && !bridgeHover.hovered) {
            collapseTimer.restart();
        }
    }

    // Hover catcher. "Extend hover area" grows it from the pill's own silhouette
    // to a band across the top of the screen (the shell widens the input mask the
    // same way).
    Item {
        id: hoverZone
        anchors.horizontalCenter: root.horizontalCenter
        anchors.top: root.top
        width: Settings.extendHoverArea ? Math.max(root.width, 700) : root.width
        height: Settings.extendHoverArea ? Math.max(root.height, 56) : root.height

        HoverHandler {
            id: notchHover
        }

        // Click/tap also opens, so the island is usable with "Open notch on
        // hover" off.
        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: {
                if (root.expanded && root.mode !== "COMPACT") {
                    root.mode = "COMPACT";
                } else {
                    root.mediaOnlyMode = false;
                    root.expandNow();
                }
            }
        }

        // ---- Gestures (General > Behaviour) ----
        // Scroll: horizontal seeks/skips the track, vertical opens/closes.
        // Disabled when expanded so inner views (homeRow, lyrics, etc.) receive gestures cleanly!
        WheelHandler {
            enabled: Settings.values.enableGestures === true && !root.expanded
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                var dy = event.angleDelta.y;
                var dx = event.angleDelta.x;
                if (Math.abs(dx) > Math.abs(dy) && Settings.values.enableHorizontalMusicGestures === true) {
                    var dir = dx * (Settings.values.reverseSwipeGestures === true ? -1 : 1);
                    var step = Settings.num("gestureSensitivity", 200) / 20;
                    if (Settings.musicGestureBehavior === "seek") {
                        mprisService.seekBy(dir > 0 ? step : -step);
                    } else {
                        if (dir > 0) mprisService.next(); else mprisService.previous();
                    }
                } else {
                    // Two-finger vertical swipe/scroll: NEVER close notch when expanded!
                    if (!root.expanded) {
                        var v = dy * (Settings.values.reverseScrollGestures === true ? -1 : 1);
                        if (v > 0) {
                            root.expandNow();
                            event.accepted = true;
                        }
                    } else {
                        // Let child views (lyrics list, scrollable panels) receive vertical scroll events
                        event.accepted = false;
                    }
                }
            }
        }

        // Horizontal drag = swipe to skip (enableGestures + horizontal gestures).
        // Only active on compact pill!
        DragHandler {
            id: swipe
            enabled: Settings.values.enableGestures === true && !root.expanded
            target: null
            xAxis.enabled: true
            yAxis.enabled: false
            onActiveChanged: {
                if (active) swipeStart = centroid.position.x;
            }
            property real swipeStart: 0
            onCentroidChanged: {
                if (!active) return;
                var dx = centroid.position.x - swipeStart;
                var threshold = Settings.num("gestureSensitivity", 200) / 2;
                if (Math.abs(dx) > threshold) {
                    var dir = dx * (Settings.values.reverseSwipeGestures === true ? -1 : 1);
                    if (Settings.values.enableHorizontalMusicGestures === true) {
                        if (Settings.musicGestureBehavior === "seek") {
                            mprisService.seekBy(dir > 0 ? 10 : -10);
                        } else {
                            if (dir > 0) mprisService.next(); else mprisService.previous();
                        }
                    }
                    swipeStart = centroid.position.x;
                }
            }
        }

        // ---- Expanded Two-Finger Horizontal Trackpad Swipe Across All Tabs ----
        // Works anywhere on the notch (including top area / header bar), without clicking or holding.
        // Excludes the calendar area on HOME tab so dates remain scrollable.
        property real tabSwipeAccumulator: 0
        Timer {
            id: tabSwipeResetTimer
            interval: 300
            repeat: false
            onTriggered: hoverZone.tabSwipeAccumulator = 0
        }
        Timer {
            id: tabSwipeCooldownTimer
            interval: 220
            repeat: false
        }

        WheelHandler {
            id: expandedTabSwipeWheel
            enabled: root.expanded && !root.mediaOnlyMode
            acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
            orientation: Qt.Horizontal
            target: null
            onWheel: event => {
                // Calendar exclusion on HOME tab
                if (root.activeTab === "HOME" && typeof homeCalendarHost !== "undefined" && homeCalendarHost && homeCalendarHost.visible) {
                    var calPos = homeCalendarHost.mapToItem(hoverZone, 0, 0);
                    var px = (event.position ? event.position.x : (event.x !== undefined ? event.x : 0));
                    var py = (event.position ? event.position.y : (event.y !== undefined ? event.y : 0));
                    if (px >= calPos.x && px <= (calPos.x + homeCalendarHost.width) &&
                        py >= calPos.y && py <= (calPos.y + homeCalendarHost.height)) {
                        event.accepted = false;
                        return;
                    }
                }

                // Timer ruler exclusion on TIMER tab (lets ruler drag/scroll freely without switching tabs)
                if (root.activeTab === "TIMER" && typeof tabTimer !== "undefined" && tabTimer && tabTimer.visible) {
                    var tPos = tabTimer.mapToItem(hoverZone, 0, 0);
                    var px = (event.position ? event.position.x : (event.x !== undefined ? event.x : 0));
                    var py = (event.position ? event.position.y : (event.y !== undefined ? event.y : 0));
                    if (px >= tPos.x && px <= (tPos.x + tabTimer.width) &&
                        py >= (tPos.y + 30) && py <= (tPos.y + tabTimer.height)) {
                        event.accepted = false;
                        return;
                    }
                }

                // If swipe cooldown is active (preventing multi-tab jump in a single finger flick), absorb extra events
                if (tabSwipeCooldownTimer.running) {
                    event.accepted = true;
                    return;
                }

                var dx = 0;
                var dy = 0;
                if (event.pixelDelta && (event.pixelDelta.x !== 0 || event.pixelDelta.y !== 0)) {
                    dx = event.pixelDelta.x;
                    dy = event.pixelDelta.y;
                } else if (event.angleDelta) {
                    dx = event.angleDelta.x / 12;
                    dy = event.angleDelta.y / 12;
                }

                // Ignore if vertical scrolling is dominant
                if (Math.abs(dx) <= Math.abs(dy) || Math.abs(dx) < 0.5) {
                    event.accepted = false;
                    return;
                }

                hoverZone.tabSwipeAccumulator += dx;
                tabSwipeResetTimer.restart();

                var threshold = 25;
                if (Math.abs(hoverZone.tabSwipeAccumulator) >= threshold) {
                    var dir = hoverZone.tabSwipeAccumulator * (Settings.values.reverseSwipeGestures === true ? -1 : 1);
                    hoverZone.tabSwipeAccumulator = 0;
                    tabSwipeCooldownTimer.restart();
                    root.switchTabByOffset(dir > 0 ? 1 : -1);
                }
                event.accepted = true;
            }
        }

        // Touchscreen only swipe support (does not capture mouse / touchpad clicks)
        DragHandler {
            id: expandedTabTouchSwipe
            enabled: root.expanded && !root.mediaOnlyMode
            acceptedDevices: PointerDevice.TouchScreen
            target: null
            xAxis.enabled: true
            yAxis.enabled: false
            property real dragStart: 0
            onActiveChanged: {
                if (active) dragStart = centroid.position.x;
            }
            onCentroidChanged: {
                if (!active) return;
                var px = centroid.position.x;
                var py = centroid.position.y;
                if (root.activeTab === "HOME" && typeof homeCalendarHost !== "undefined" && homeCalendarHost && homeCalendarHost.visible) {
                    var calPos = homeCalendarHost.mapToItem(hoverZone, 0, 0);
                    if (px >= calPos.x && px <= (calPos.x + homeCalendarHost.width) &&
                        py >= calPos.y && py <= (calPos.y + homeCalendarHost.height)) {
                        return;
                    }
                }
                var dx = centroid.position.x - dragStart;
                var threshold = 30;
                if (Math.abs(dx) >= threshold) {
                    var dir = dx * (Settings.values.reverseSwipeGestures === true ? -1 : 1);
                    dragStart = centroid.position.x;
                    root.switchTabByOffset(dir > 0 ? 1 : -1);
                }
            }
        }
    }

    // ---- Sneak peek (Media > "Enable sneak peek") ----
    // A track change briefly pulls the island open, then lets it go.
    Connections {
        target: mprisService
        function onTrackTitleChanged() {
            if (mprisService.trackTitle === "" || mprisService.trackTitle === "No Media Playing") return;
            if (!Settings.sneakPeek || !Settings.sneakPeekOnTrackChange) return;
            if (root.hudActive) return;
            root.sneakActive = true;
            root.mode = "EXPANDED";
            root.activeTab = "HOME";
            sneakTimer.restart();
        }
    }

    Connections {
        target: audio
        function onHeadphoneConnected(name) {
            if (Settings.values.enableHeadphoneDetection !== false) {
                if (root.hudActive) return;
                root.sneakActive = true;
                root.mode = "EXPANDED";
                sneakTimer.restart();
            }
        }
    }

    property bool sneakActive: false
    Timer {
        id: sneakTimer
        interval: Settings.sneakPeekStyle === "compact" ? 2200 : 3400
        onTriggered: {
            root.sneakActive = false;
            if (!root.pointerInNotch && !root.wantsKeyboard) root.mode = "COMPACT";
        }
    }

    // ---- Battery HUD (System > Battery) ----
    property int _lastBattery: -1
    property bool _lastCharging: false
    onVisibleChanged: {} // no-op; keeps the binding engine quiet on teardown

    Connections {
        target: ColorPickerService
        function onFailed(reason) {
            root.hudColorText = reason;
            root.hudColor = Colors.textTertiary;
            root.showHud("color", 1, 4);
        }
        function onPicked(value) {
            root.hudColorText = value;
            root.hudColor = /^#?[0-9a-fA-F]{6}$/.test(value)
                            ? (value[0] === "#" ? value : "#" + value) : Colors.white;
            if (Settings.values.colorPickerDisplayMode === "panel") {
                root.showHud("color", 1, 4);
            } else {
                root.showHud("color", 1, 3);
            }
        }
    }

    Connections {
        target: sysService
        function onBatteryPercentChanged() {
            var level = sysService.batteryPercent;
            var wasUnknown = root._lastBattery < 0;
            var charging = sysService.isCharging;
            var changedToCharging = charging && !root._lastCharging;

            if (!wasUnknown && Settings.values.enableSystemHUD !== false
                && Settings.values.showPowerStatusNotifications !== false) {
                if (changedToCharging && Settings.values.showChargingBatteryHUD !== false) {
                    root.showHud("battery", level / 100, Settings.num("chargingBatteryHUDDuration", 2));
                } else if (level <= 20 && root._lastBattery > 20
                           && Settings.values.showLowBatteryHUD !== false) {
                    root.showHud("battery", level / 100, Settings.num("lowBatteryHUDDuration", 6));
                } else if (level >= 100 && root._lastBattery < 100
                           && Settings.values.showFullBatteryHUD !== false) {
                    root.showHud("battery", level / 100, Settings.num("fullBatteryHUDDuration", 4));
                }
            }
            root._lastBattery = level;
            root._lastCharging = charging;
        }
    }

    // "Minimum hover duration": the pointer must rest before the notch opens.
    Timer {
        id: hoverOpenTimer
        interval: Math.max(0, Settings.minHoverDuration * 1000)
        repeat: false
        onTriggered: {
            if (root.pointerInNotch && !root.expanded) root.expandNow();
        }
    }

    // Default tab when the island opens. DynamicIslandViewModel.close() sets
    // the view back to Home unless "Remember last tab" is on, so the island
    // never reopens on STATS/TIMER just because the pointer reached it.
    function expandNow() {
        if (root.lockScreenActive || root.expanded) return;
        root.mediaOnlyMode = false;
        root.mode = "EXPANDED";
        if (Settings.openLastTab) {
            root.activeTab = Settings.str("lastTab", "HOME");
        } else if (notifService.hasActiveNotification) {
            root.activeTab = "CLIPBOARD";
        } else {
            root.activeTab = "HOME";
        }
    }

    Timer {
        id: collapseTimer
        // General > Behaviour "waitInterval": how long the island lingers after
        // the pointer leaves.
        interval: Math.max(0, Settings.waitInterval * 1000)
        repeat: false
        onTriggered: {
            // "Auto-close when idle" off keeps the notch open until the user
            // closes it (tap, close gesture, or an action that collapses).
            if (Settings.autoCloseNotch && !root.pointerInNotch
                && !quickAccessHover.hovered && !bridgeHover.hovered
                && !root.wantsKeyboard
                && root.mode !== "COMPACT" && !timerService.isRunning) {
                root.mode = "COMPACT";
            }
        }
    }

    // ---- Content ----
    // Masked to the notch/pill silhouette so nothing (notably the media
    // glow) can paint outside the shape.
    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: root.island ? contentMaskPill : contentMask
        }

    Item {
        anchors.fill: parent
        anchors.leftMargin: root.sideInset
        anchors.rightMargin: root.sideInset
        clip: true

        // 1. Compact pill
        CompactPill {
            id: compactPill
            visible: opacity > 0
            opacity: (root.restHidden || root.hudActive || root.faceIdActive || root.lockScreenActive) ? 0 : root.compactProgress
            scale: 0.88 + 0.12 * root.compactProgress
            transformOrigin: Item.Center
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -root.pinnedShownHeight / 2
            width: Math.min(implicitWidth, parent.width - 8)
            isMediaPlaying: mprisService.isPlaying
            title: mprisService.hasMedia ? mprisService.trackTitle : ""
            artist: mprisService.hasMedia ? mprisService.trackArtist : ""
            tintColor: mprisService.brandColor
            artUrl: mprisService.persistentArtUrl !== "" ? mprisService.persistentArtUrl : mprisService.artUrl
            batteryLevel: sysService.batteryPercent
            isCharging: sysService.isCharging
            minimalistic: Settings.minimalisticUI
            showBattery: Settings.showBattery
            minimalBattery: Settings.values.showMinimalisticBatteryIndicator === true
            percentInside: Settings.values.showBatteryPercentInside === true
            visualizer: Settings.musicVisualizer && Settings.closedShowVisualizer
            showAlbumArt: Settings.closedShowAlbumArt
            showTrackTitle: Settings.closedShowTrackTitle
            showClock: Settings.closedShowClock
            notifActive: !root.lockScreenActive
                         && Settings.closedNotchNotifications
                         && notifService.hasActiveNotification
                         && !root.expanded
            notifApp: notifService.appName
            notifSummary: notifService.summary
            notifBody: notifService.body
            notifIcon: notifService.appIcon
            onNotificationClicked: {
                root.mode = "EXPANDED";
                root.activeTab = "CLIPBOARD";
            }
            onAlbumArtClicked: {
                root.mediaOnlyMode = true;
                root.mode = "EXPANDED";
                root.activeTab = "HOME";
            }
            barCount: Settings.visualizerBarCount
            reduceMotion: Settings.reduceMotionEnabled
            idleAlive: !mprisService.hasMedia && !root.hudActive && !Settings.reduceMotionEnabled
            timerActive: timerService.isRunning
                         && Settings.closedShowTimer
            timerText: timerService.formattedTime
        }

        // 1b. Glance Face ID Indicator (injected into existing notch)
        GlanceOverlay.FaceIdIndicator {
            id: faceIdIndicator
            visible: opacity > 0
            opacity: (root.faceIdActive && !root.expanded) ? root.compactProgress : 0
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.faceIdBigSquare ? 0 : (-root.pinnedShownHeight / 2)
            state: root.faceIdState
            style: root.faceIdStyle
        }

        // 1c. Glance 9-Direction Face ID Registration (inside expanded notch)
        GlanceOverlay.NotchFaceEnrollView {
            id: notchFaceEnroll
            anchors.centerIn: parent
            visible: root.faceEnrollOpen && root.contentProgress > 0.05
            opacity: root.faceEnrollOpen ? root.contentProgress : 0
            active: root.faceEnrollOpen
            identityName: root.faceEnrollName
            onCloseRequested: {
                root.faceEnrollOpen = false;
                root.mode = "COMPACT";
            }
            onEnrollCompleted: root.faceEnrollCompleted()
        }

        // 2. Pinned lyrics: the current line (and its neighbours) kept under
        // the closed pill while "Pin lyrics when closed" is on.
        PinnedLyrics {
            id: pinnedLyrics
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Atoll.pinnedLyricsGap
            width: parent.width
            visible: opacity > 0.01
            opacity: (root.pinnedEligible && lyricsService.availability === "timed")
                ? root.compactProgress : 0
            slots: root.pinnedSlotList
            sweepProgress: lyricsService.sweepProgress
            highlightStyle: Settings.lyricHighlightStyle
            tint: Settings.tintArtByPlayer ? mprisService.brandColor : Colors.textSecondary
        }

        // 3. System HUD (Controls > HUD): takes the pill's place while a value
        // change is being reported.
        HudWidget {
            id: hud
            anchors.centerIn: parent
            visible: opacity > 0.01
            opacity: root.hudActive ? 1 : 0
            scale: 0.94 + 0.06 * opacity
            Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
            kind: root.hudKind
            value: root.hudValue
            muted: audio.muted
            charging: sysService.isCharging
            colorText: root.hudColorText
            tint: root.hudKind === "color" ? root.hudColor
                  : (root.hudKind === "battery"
                     ? (sysService.isCharging ? Colors.systemGreen
                        : (root.hudValue <= 0.2 ? Colors.systemRed : Colors.white))
                     : Colors.white)
            vertical: Settings.verticalHUD
            circular: Settings.circularHUD
        }

        // Output picker, raised by the media player's output button.
        OutputMenu {
            id: audioPopup
            parent: root
            sinks: audio.sinks
            current: audio.defaultSink
            onPicked: name => audio.setDefaultSink(name)
        }

        // 2. Expanded interface
        ColumnLayout {
            visible: opacity > 0 && !root.faceEnrollOpen
            opacity: root.contentProgress
            scale: 0.96 + 0.04 * root.contentProgress
            transformOrigin: Item.Top
            anchors.fill: parent
            // Notch and menu-bar panels sit flush with the window's top edge,
            // where the content mask's first texel row shaves the active-tab
            // capsule (its 30px pill is taller than the 26px strip, so the top
            // lands exactly on y=0). Three pixels of black headroom keep the
            // pill fully round; the island already floats clear of the edge.
            anchors.topMargin: root.island ? 0 : 3
            spacing: 0

            NotchHeaderBar {
                id: headerBar
                visible: !root.mediaOnlyMode && root.activeTab !== "CONTROLS" && root.activeTab !== "SECTIONS"
                Layout.preferredHeight: visible ? Atoll.headerButton : 0
                Layout.topMargin: visible ? Atoll.headerPadding : 0
                presentation: root.presentation
                closedWidth: Atoll.closedWidth
                activeTab: root.activeTab
                showControls: Settings.controlCenterEnabled
                batteryLevel: sysService.batteryPercent
                isCharging: sysService.isCharging
                showTimer: Settings.timerFeature
                showShelf: Settings.shelf
                // The merged Notes tab carries the clipboard in "separateTab" mode.
                showClipboardTab: Settings.clipboardSplit
                showClipboardDedicatedTab: root.hasDedicatedClipboardTab
                // Atoll hides the header clipboard icon in "separateTab" mode;
                // there the clipboard is part of the Notes tab. In "notchTab"
                // mode the dedicated CLIPBOARD tab is already in the strip, so
                // the trailing clipboard capsule would be a second copy of the
                // same thing - the tab is the entry point there.
                showClipboardAction: Settings.clipboardHasAction
                                     && Settings.values.showClipboardIcon !== false
                                     && !root.hasDedicatedClipboardTab
                showStats: true
                showNotes: Settings.notesEnabled
                showDownloads: Settings.values.enableDownloadsWidget === true
                showTerminal: Settings.terminalEnabled
                showUsage: Settings.llmUsageEnabled
                showChat: Settings.chatEnabled
                showSnippets: Settings.snippetsEnabled
                showScratchpad: Settings.scratchpadEnabled
                showTeleprompter: Settings.teleprompterEnabled
                reduceMotion: Settings.reduceMotionEnabled
                showColorPicker: Settings.colorPickerIcon
                showBattery: Settings.showBattery
                showSettings: Settings.settingsIcon
                accentColor: Settings.accent
                showCaffeinate: Settings.values.enableCaffeinate === true
                                && Settings.values.showCaffeinateIcon !== false
                caffeinateActive: caffeinate.active
                extrasOpen: root.extrasOpen
                galleryOpen: root.activeTab === "SECTIONS"
                onCaffeinateToggled: caffeinate.toggle()
                onExtrasToggled: {
                    root.extrasOpen = !root.extrasOpen;
                }
                onGalleryToggled: {
                    root.extrasOpen = false;
                    if (root.activeTab === "SECTIONS") {
                        root.activeTab = root.previousTab || "HOME";
                    } else {
                        root.previousTab = root.activeTab;
                        root.activeTab = "SECTIONS";
                    }
                }
                onTabSelected: tab => {
                    root.extrasOpen = false;
                    root.galleryOpen = false;
                    // Both popovers float over the tab content, so switching tabs
                    // (or dismissing the extras menu) puts them away.
                    root.colorPopoverOpen = false;
                    root.clipboardPopoverOpen = false;
                    root.activeTab = tab;
                }
                onActionTriggered: action => {
                    if (action === "clipboard") {
                        // Atoll routes the header clipboard button by
                        // clipboardDisplayMode. The button is hidden in
                        // "separateTab" mode (the clipboard lives in the Notes
                        // tab), so that branch is only a fallback here.
                        if (Settings.clipboardMode === "panel") {
                            root.clipboardPanelRequested();
                            root.mode = "COMPACT";
                        } else if (Settings.clipboardMode === "popover") {
                            root.mode = "EXPANDED";
                            root.clipboardPopoverOpen = !root.clipboardPopoverOpen;
                        } else if (root.hasDedicatedClipboardTab) {
                            // notchTab: a second tap on the button leaves the tab.
                            root.mode = "EXPANDED";
                            root.activeTab = root.activeTab === "CLIPBOARD" ? "HOME" : "CLIPBOARD";
                        } else {
                            root.mode = "EXPANDED";
                            root.activeTab = root.activeTab === "NOTES" ? "HOME" : "NOTES";
                        }
                    } else if (action === "colorpicker") {
                        if (Settings.values.enableColorPickerFeature === false) return;
                        // Pick straight off the screen like hyprpicker: collapse
                        // the island, freeze the desktop, click to copy.
                        root.colorPopoverOpen = false;
                        root.mode = "COMPACT";
                        ColorPickerService.pick();
                    } else if (action === "settings") {
                        root.settingsRequested();
                    }
                }
            }

            Item {
                id: tabContentHost

                // Preferred width (not Layout.fillWidth): the ColumnLayout's
                // fill pass sizes this child against the window width instead
                // of its own, pushing every tab's right edge 2*sideInset past
                // the notch (chopped dash borders, the old chopped "Open"
                // button). The preferred value tracks the parent directly, so
                // the panel always lands inside the mask.
                Layout.preferredWidth: parent.width - 2 * Atoll.headerPadding
                Layout.fillHeight: true
                Layout.margins: Atoll.headerPadding
                // Atoll blurs the view content while the notch is closed
                // (NotchHomeView: .blur(radius: closed ? 30 : 0)), which is what
                // makes the open/close read as a blur-replace rather than a fade.
                layer.enabled: root.p < 0.999 && root.p > 0.001 && !Settings.reduceMotionEnabled
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blur: 30 * (1 - root.p)
                    blurMax: 40
                }

                // Standalone Minimalist Media Player (Activated by clicking album art on compact pill)
                Loader {
                    id: miniMusicViewLoader
                    anchors.fill: parent
                    visible: root.mediaOnlyMode
                    source: "MiniMusicView.qml"
                    Binding {
                        target: miniMusicViewLoader.item
                        property: "mprisService"
                        value: mprisService
                    }
                    Binding {
                        target: miniMusicViewLoader.item
                        property: "lyricsService"
                        value: lyricsService
                    }
                    Connections {
                        target: miniMusicViewLoader.item
                        ignoreUnknownSignals: true
                        function onToggleLyricsRequested() {
                            if (miniMusicViewLoader.item) {
                                root.mediaLyricsOpen = miniMusicViewLoader.item.showLyrics;
                            }
                        }
                    }
                }

                // ---- Home: media player beside the calendar ----
                // NotchHomeView.mainContent = HStack(alignment: .top) { MusicPlayerView;
                // CalendarView }. The player carries the wider share (the
                // reference notch renders roughly 58:42), and either pane takes
                // the whole tab when the other is hidden.
                Item {
                    id: homeRow
                    anchors.fill: parent


                    // Tab transition (Atoll-style): crossfade with a slight
                    // slide + scale; the direction follows the tab's position
                    // relative to the active one, so the outgoing view exits
                    // opposite the incoming one. `enabled` isolates input
                    // while the outgoing view is still fading.
                    property real _slide: root.activeTab === "HOME" ? 0
                        : root.tabRel("HOME") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "HOME" ? 1 : 0
                    enabled: root.activeTab === "HOME"
                    scale: root.activeTab === "HOME" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: homeRow._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }

                    readonly property real gap: 12
                    // Media > "Standard media controls" + "Auto-hide inactive
                    // notch media player" (NotchHomeView.shouldShowMusicPlayer).
                    readonly property bool mediaVisible: Settings.standardMediaControls
                        && (!Settings.autoHideInactiveMedia || mprisService.hasMedia)
                    readonly property bool sideLyrics: root.sideLyricsActive
                    // The side panel and the calendar never share the row.
                    readonly property bool calendarVisible: Settings.showCalendar && !homeRow.sideLyrics
                    readonly property bool mirror: Settings.showMirror && root.cameraAvailable && root.expanded

                    // Column geometry, laid out left to right (MusicPlayerView,
                    // optional side lyrics, optional calendar, optional mirror).
                    readonly property var cols: homeRow.computeColumns()

                    function computeColumns() {
                        var g = homeRow.gap;
                        var media = homeRow.mediaVisible;
                        var cal = homeRow.calendarVisible;
                        var side = homeRow.sideLyrics;
                        var mir = homeRow.mirror;
                        var out = {
                            player: { x: 0, w: 0 },
                            calendar: { x: 0, w: 0 },
                            panel: { x: 0, w: 0 },
                            mirror: { x: 0, w: 0 }
                        };
                        var n = (media ? 1 : 0) + (cal ? 1 : 0) + (side ? 1 : 0) + (mir ? 1 : 0);
                        var avail = Math.max(0, homeRow.width - Math.max(0, n - 1) * g);

                        if (side) {
                            var panel = Math.max(0, Settings.lyricsPanelWidth);
                            var off = Settings.lyricsPanelOffset;
                            var leftover = Math.max(0, avail - panel - Math.abs(off));
                            var pw = 0;
                            var mw = 0;
                            if (mir) {
                                pw = Math.max(Atoll.sideLyricsMinPlayerWidth, Math.round(leftover / 2));
                                mw = Math.max(0, leftover - pw);
                            } else {
                                pw = Math.max(Atoll.sideLyricsMinPlayerWidth, leftover);
                            }
                            out.player = { x: 0, w: media ? pw : 0 };
                            var panelX = (media ? pw + g : 0) + off;
                            out.panel = { x: panelX, w: panel };
                            out.mirror = { x: panelX + panel + g, w: mir ? mw : 0 };
                            return out;
                        }

                        if (mir) {
                            var mw2 = Math.max(Atoll.sideLyricsMinMirrorWidth, Math.round(avail * 0.22));
                            var rest = Math.max(0, avail - mw2);
                            if (cal && media) {
                                out.player.w = Math.round(rest * 0.58);
                                out.calendar.w = rest - out.player.w;
                            } else if (cal) {
                                out.calendar.w = rest;
                            } else {
                                out.player.w = media ? rest : 0;
                            }
                            out.calendar.x = out.player.w > 0 ? out.player.w + g : 0;
                            out.mirror.x = (out.player.w + out.calendar.w)
                                + ((out.player.w > 0 || out.calendar.w > 0) ? g : 0);
                            out.mirror.w = mw2;
                            return out;
                        }

                        if (cal && media) {
                            out.player.w = Math.round(avail * 0.58);
                            out.calendar.w = avail - out.player.w;
                            out.calendar.x = out.player.w + g;
                        } else if (cal) {
                            out.calendar.w = avail;
                        } else if (media) {
                            out.player.w = avail;
                        }
                        return out;
                    }

                    Item {
                        id: homeMediaHost
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        x: homeRow.cols.player.x
                        width: homeRow.cols.player.w
                        visible: homeRow.mediaVisible && width > 0

                        MediaWidget {
                            trackTitle: mprisService.trackTitle
                            trackArtist: mprisService.trackArtist
                            artUrl: mprisService.persistentArtUrl !== "" ? mprisService.persistentArtUrl : mprisService.artUrl
                            isPlaying: mprisService.isPlaying
                            hasMedia: mprisService.hasMedia
                            progress: mprisService.progress
                            positionSeconds: mprisService.position
                            lengthSeconds: mprisService.length
                            shuffleActive: mprisService.shuffleActive
                            loopActive: mprisService.looping
                            loopOne: mprisService.loopingOne
                            appIconSource: mprisService.appIconSource
                            brandColor: mprisService.brandColor
                            tintArtist: Settings.tintArtByPlayer
                            lighting: Settings.lighting
                            parallax: Settings.reduceMotionEnabled ? 0 : Settings.parallax
                            reduceMotion: Settings.reduceMotionEnabled
                            showShuffleRepeat: Settings.shuffleAndRepeat
                            showOutputControl: Settings.mediaOutputControl
                            slots: Settings.slots
                            showStandardControls: Settings.standardMediaControls
                            skipBehavior: Settings.musicSkipBehavior
                            waveformScrubber: Settings.waveformScrubber
                            showVisualizer: Settings.musicVisualizer
                            showInlineLyric: Settings.lyrics && homeRow.calendarVisible
                            inlineLyric: lyricsService.currentLine
                            inlineInstrumental: lyricsService.isInstrumentalBreak
                            sliderColor: Settings.sliderColor === "player" ? mprisService.brandColor
                                       : Settings.sliderColor === "accent" ? Settings.accent
                                       : "#ffffff"
                            onPlayPauseClicked: mprisService.playPause()
                            onNextClicked: mprisService.next()
                            onPrevClicked: mprisService.previous()
                            onShuffleClicked: mprisService.toggleShuffle()
                            onRepeatClicked: mprisService.cycleLoop()
                            onArtClicked: mprisService.focusActivePlayer()
                            onSeekRequested: fraction => mprisService.seek(fraction)
                            onSeekBackClicked: mprisService.seekBy(-10)
                            onSeekForwardClicked: mprisService.seekBy(10)
                            onOutputClicked: audioPopup.opened ? audioPopup.close() : audioPopup.open()
                        }
                    }

                    Item {
                        id: homeCalendarHost
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        x: homeRow.cols.calendar.x
                        width: homeRow.cols.calendar.w
                        visible: homeRow.calendarVisible && width > 0

                        // NotchHomeView swaps CalendarView for the two-pane
                        // StandaloneCalendarView when the player is hidden.
                        CalendarWidget {
                            visible: homeRow.mediaVisible
                            events: calendar.upcoming
                        }

                        StandaloneCalendar {
                            anchors.fill: parent
                            visible: !homeRow.mediaVisible
                            events: calendar.agenda
                        }
                    }

                    Item {
                        id: homeLyricsHost
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        x: homeRow.cols.panel.x
                        width: homeRow.cols.panel.w
                        visible: homeRow.sideLyrics && width > 0

                        LyricsPanel {
                            anchors.fill: parent
                            lines: lyricsService.lines
                            duration: lyricsService.duration
                            availability: lyricsService.availability
                            currentIndex: lyricsService.currentIndex
                            sweepProgress: lyricsService.sweepProgress
                            placeholder: lyricsService.placeholder
                            highlightStyle: Settings.lyricHighlightStyle
                            tint: Settings.tintArtByPlayer ? mprisService.brandColor : Colors.textSecondary
                            pinned: Settings.pinLyricsWhenClosed
                            onPinToggled: Settings.toggle("pinLyricsWhenClosed")
                        }
                    }

                    Item {
                        id: homeMirrorHost
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        x: homeRow.cols.mirror.x
                        width: homeRow.cols.mirror.w
                        visible: homeRow.mirror && width > 0

                        CameraMirror {
                            id: camMirror
                            anchors.fill: parent
                            device: mediaDevices.videoInputs.length > 0
                                ? mediaDevices.videoInputs[0] : null
                            shape: Settings.values.mirrorShape
                            active: homeRow.mirror
                            cornerRadiusScaling: Settings.cornerRadiusScaling
                        }
                    }
                }

                SystemWidget {
                    id: tabStats
                    // Tab transition (Atoll-style): crossfade with a slight
                    // slide + scale; the direction follows the tab's position
                    // relative to the active one, so the outgoing view exits
                    // opposite the incoming one. `enabled` isolates input
                    // while the outgoing view is still fading.
                    property real _slide: root.activeTab === "STATS" ? 0
                        : root.tabRel("STATS") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "STATS" ? 1 : 0
                    enabled: root.activeTab === "STATS"
                    scale: root.activeTab === "STATS" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: tabStats._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    cpuUsage: sysService.cpuUsage
                    ramUsage: sysService.ramUsage
                    ramUsedMb: sysService.ramUsedMb
                    ramTotalMb: sysService.ramTotalMb
                    batteryPercent: sysService.batteryPercent
                    isCharging: sysService.isCharging
                    gpuUsage: sysService.gpuUsage
                    hasGpu: sysService.hasGpu
                    netDown: sysService.netDown
                    netUp: sysService.netUp
                    diskRead: sysService.diskRead
                    diskWrite: sysService.diskWrite
                    cpuHistory: sysService.cpuHistory
                    memHistory: sysService.memHistory
                    gpuHistory: sysService.gpuHistory
                    netDownHistory: sysService.netDownHistory
                    netUpHistory: sysService.netUpHistory
                    diskReadHistory: sysService.diskReadHistory
                    diskWriteHistory: sysService.diskWriteHistory
                    showCPU: Settings.statsShowCPU
                    showMemory: Settings.statsShowMemory
                    showGPU: Settings.statsShowGPU
                    showNetwork: Settings.statsShowNetwork
                    showDisk: Settings.statsShowDisk
                }

                // ---- Usage tab (Atoll's NotchLLMUsageView) ----
                // Atoll refreshes on the view's .onAppear; a tab switch is the
                // same moment here. The service debounces to one scan a minute.
                AiChatView {
                    id: tabChat
                    anchors.fill: parent
                    property real _slide: root.activeTab === "CHAT" ? 0
                        : root.tabRel("CHAT") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "CHAT" ? 1 : 0
                    enabled: root.activeTab === "CHAT"
                    scale: root.activeTab === "CHAT" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: tabChat._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                }

                LLMUsageView {
                    id: tabUsage
                    anchors.fill: parent
                    // Tab transition (Atoll-style): crossfade with a slight
                    // slide + scale; the direction follows the tab's position
                    // relative to the active one, so the outgoing view exits
                    // opposite the incoming one. `enabled` isolates input
                    // while the outgoing view is still fading.
                    property real _slide: root.activeTab === "USAGE" ? 0
                        : root.tabRel("USAGE") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "USAGE" ? 1 : 0
                    enabled: root.activeTab === "USAGE"
                    scale: root.activeTab === "USAGE" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: tabUsage._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    service: LLMUsageService
                    providers: Settings.llmProviders.filter(
                        p => Settings.llmProviderEnabled(p.id))
                    featureEnabled: Settings.llmUsageEnabled
                    onVisibleChanged: if (visible) LLMUsageService.refreshAll(
                        Settings.llmEnabledProviders, false)
                }

                TimerWidget {
                    id: tabTimer
                    // Tab transition (Atoll-style): crossfade with a slight
                    // slide + scale; the direction follows the tab's position
                    // relative to the active one, so the outgoing view exits
                    // opposite the incoming one. `enabled` isolates input
                    // while the outgoing view is still fading.
                    property real _slide: root.activeTab === "TIMER" ? 0
                        : root.tabRel("TIMER") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "TIMER" ? 1 : 0
                    enabled: root.activeTab === "TIMER"
                    scale: root.activeTab === "TIMER" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: tabTimer._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    formattedTime: timerService.formattedTime
                    isRunning: timerService.isRunning
                    timerMode: timerService.mode
                    secondsRemaining: timerService.secondsRemaining
                    selectedMinutes: timerService.selectedMinutes
                    pomodoroPhase: timerService.pomodoroPhase
                    presets: Settings.values.timerPresets || []
                    displayMode: Settings.str("timerDisplayMode", "tab")
                    onStartTimer: seconds => timerService.startTimer(seconds)
                    onStartPomodoro: timerService.startPomodoro()
                    onStartStopwatch: timerService.startStopwatch()
                    onTogglePause: timerService.togglePause()
                    onResetTimer: timerService.reset()
                    onSetMode: mode => timerService.setMode(mode)
                    onSetMinutes: mins => {
                        timerService.selectedMinutes = mins;
                        if (!timerService.isRunning) {
                            timerService.secondsRemaining = mins * 60;
                            timerService.initialSeconds = mins * 60;
                        }
                    }
                }

                TerminalView {
                    id: tabTerminal
                    anchors.fill: parent
                    // Tab transition (Atoll-style): crossfade with a slight
                    // slide + scale; the direction follows the tab's position
                    // relative to the active one, so the outgoing view exits
                    // opposite the incoming one. `enabled` isolates input
                    // while the outgoing view is still fading.
                    property real _slide: root.activeTab === "TERMINAL" ? 0
                        : root.tabRel("TERMINAL") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "TERMINAL" ? 1 : 0
                    enabled: root.activeTab === "TERMINAL"
                    scale: root.activeTab === "TERMINAL" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: tabTerminal._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    service: TerminalService
                    featureEnabled: Settings.terminalEnabled
                    shellName: Settings.terminalShell
                    emulator: TerminalService.emulator
                    quickCommands: Settings.terminalCommands
                }

                DownloadsView {
                    id: tabDownloads
                    // Tab transition (Atoll-style): crossfade with a slight
                    // slide + scale; the direction follows the tab's position
                    // relative to the active one, so the outgoing view exits
                    // opposite the incoming one. `enabled` isolates input
                    // while the outgoing view is still fading.
                    property real _slide: root.activeTab === "DOWNLOADS" ? 0
                        : root.tabRel("DOWNLOADS") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "DOWNLOADS" ? 1 : 0
                    enabled: root.activeTab === "DOWNLOADS"
                    scale: root.activeTab === "DOWNLOADS" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: tabDownloads._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    entries: downloads.entries
                    onOpenRequested: path => downloads.open(path)
                    onOpenFolder: root.exec("xdg-open " + downloads.dir)
                }

                // ---- Merged Notes tab (Atoll's NotchNotesView) ----
                // In "Separate tab" mode the clipboard is listed beside the notes,
                // split by a divider; in "notchTab" mode it gets its own tab.
                NotesClipboardView {
                    id: notesClipboard
                    anchors.fill: parent
                    // Tab transition (Atoll-style): crossfade with a slight
                    // slide + scale; the direction follows the tab's position
                    // relative to the active one, so the outgoing view exits
                    // opposite the incoming one. `enabled` isolates input
                    // while the outgoing view is still fading.
                    property real _slide: root.activeTab === "NOTES" ? 0
                        : root.tabRel("NOTES") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "NOTES" ? 1 : 0
                    enabled: root.activeTab === "NOTES"
                    scale: root.activeTab === "NOTES" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: notesClipboard._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    clipboardVisible: Settings.clipboardSplit && root.activeTab !== "CLIPBOARD"
                    notesVisible: Settings.notesEnabled
                    entries: ClipboardService.entries
                    notes: notes.notes
                    imageDir: notes.imageDir
                    notePinning: Settings.notePinning
                    noteSearch: Settings.noteSearch
                    noteColorFiltering: Settings.noteColorFiltering
                    noteFromClipboard: Settings.noteFromClipboard
                    noteCharCount: Settings.noteCharCount
                    hasNotification: notifService.hasActiveNotification
                    appName: notifService.appName
                    summary: notifService.summary
                    body: notifService.body
                    appIcon: notifService.appIcon
                    onPickRequested: id => {
                        ClipboardService.pick(id);
                        root.mode = "COMPACT";
                    }
                    onRemoveRequested: id => ClipboardService.remove(id)
                    onClearRequested: ClipboardService.clear()
                    onDismissClicked: {
                        notifService.dismiss();
                        root.mode = "COMPACT";
                    }
                    onNoteAdded: (title, body, colorIndex, image) => notes.add(title, body, colorIndex, image)
                    onNoteUpdated: (id, title, body, colorIndex, image) => notes.update(id, title, body, colorIndex, image)
                    onNoteRemoved: id => notes.remove(id)
                    onNotePinned: id => notes.togglePin(id)
                    onAllCleared: notes.clearAll()
                    onNoteCopyRequested: text => root.copyToClipboard(text)
                    onNotePasteRequested: intoEditor => root.readClipboardForNotes(intoEditor)
                    onNoteImageDiscarded: path => notes.removeFile(path)
                }

                // Dedicated clipboard tab (clipboardDisplayMode == "notchTab").
                Item {
                    id: tabClipboard
                    anchors.fill: parent
                    // Tab transition (Atoll-style): crossfade with a slight
                    // slide + scale; the direction follows the tab's position
                    // relative to the active one, so the outgoing view exits
                    // opposite the incoming one. `enabled` isolates input
                    // while the outgoing view is still fading.
                    property real _slide: root.activeTab === "CLIPBOARD" ? 0
                        : root.tabRel("CLIPBOARD") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "CLIPBOARD" ? 1 : 0
                    enabled: root.activeTab === "CLIPBOARD"
                    scale: root.activeTab === "CLIPBOARD" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: tabClipboard._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }

                    ClipboardView {
                        anchors.fill: parent
                        columns: 2
                        entries: ClipboardService.entries
                        hasNotification: notifService.hasActiveNotification
                        appName: notifService.appName
                        summary: notifService.summary
                        body: notifService.body
                        appIcon: notifService.appIcon
                        onPickRequested: id => {
                            ClipboardService.pick(id);
                            root.mode = "COMPACT";
                        }
                        onRemoveRequested: id => ClipboardService.remove(id)
                        onClearRequested: ClipboardService.clear()
                        onDismissClicked: {
                            notifService.dismiss();
                            root.mode = "COMPACT";
                        }
                    }
                }
                // ---- Snippets (ported from Cyclop, lazy-loaded) ----
                Loader {
                    id: tabSnippetsLoader
                    anchors.fill: parent
                    active: Settings.snippetsEnabled && root.activeTab === "SNIPPETS"
                    visible: !root.mediaOnlyMode && root.activeTab === "SNIPPETS"
                    source: "SnippetsView.qml"
                }

                // ---- Scratchpad (ported from Cyclop, lazy-loaded) ----
                Loader {
                    id: tabScratchpadLoader
                    anchors.fill: parent
                    active: Settings.scratchpadEnabled && root.activeTab === "SCRATCHPAD"
                    visible: !root.mediaOnlyMode && root.activeTab === "SCRATCHPAD"
                    source: "ScratchpadView.qml"
                }

                // ---- Teleprompter (ported from Cyclop, lazy-loaded) ----
                Loader {
                    id: tabTeleprompterLoader
                    anchors.fill: parent
                    active: Settings.teleprompterEnabled && root.activeTab === "TELEPROMPTER"
                    visible: !root.mediaOnlyMode && root.activeTab === "TELEPROMPTER"
                    source: "TeleprompterView.qml"
                }

                // ---- Shelf: Quick Share tile + drop panel ----
                ShelfView {
                    id: shelfView
                    // Tab transition (Atoll-style): crossfade with a slight
                    // slide + scale; the direction follows the tab's position
                    // relative to the active one, so the outgoing view exits
                    // opposite the incoming one. `enabled` isolates input
                    // while the outgoing view is still fading.
                    property real _slide: root.activeTab === "SHELF" ? 0
                        : root.tabRel("SHELF") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "SHELF" ? 1 : 0
                    enabled: root.activeTab === "SHELF"
                    scale: root.activeTab === "SHELF" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: shelfView._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }


                }

                // Shima Control Center: quick controls platter, media, triple sliders
                ControlCenterView {
                    id: controlCenterView
                    anchors.fill: parent
                    audioService: audio
                    brightnessService: brightness
                    caffeinateService: caffeinate
                    mprisService: mprisService
                    notifService: notifService
                    sysService: sysService
                    onGalleryClicked: {
                        root.extrasOpen = false;
                        if (root.activeTab === "SECTIONS") {
                            root.activeTab = "CONTROLS";
                        } else {
                            root.previousTab = "CONTROLS";
                            root.activeTab = "SECTIONS";
                        }
                    }

                    property real _slide: root.activeTab === "CONTROLS" ? 0
                        : root.tabRel("CONTROLS") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "CONTROLS" ? 1 : 0
                    enabled: root.activeTab === "CONTROLS"
                    scale: root.activeTab === "CONTROLS" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: controlCenterView._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }


                }

                // ---- Extras menu (header "…") ----
                // Dims the tab content behind a row of large tiles, like Atoll's
                // DynamicIslandExtrasMenu.
                Rectangle {
                    anchors.fill: parent
                    visible: root.extrasOpen
                    radius: Metrics.r12
                    color: Qt.rgba(0, 0, 0, 0.55)

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.extrasOpen = false
                    }

                    ExtrasMenu {
                        anchors.centerIn: parent
                        onHideRequested: {
                            root.extrasOpen = false;
                            root.mode = "COMPACT";
                        }
                        onSettingsRequested: {
                            root.extrasOpen = false;
                            root.settingsRequested();
                        }
                        onExitRequested: {
                            root.extrasOpen = false;
                            root.exec("\"" + Quickshell.shellDir.toString().replace(/^file:\/\//, "")
                                      + "/bin/atoll\" stop");
                        }
                    }
                }

                // ---- Section Gallery Tab (1:1 Vorssaint Destination Launcher) ----
                TabsGalleryPanel {
                    id: tabSections
                    anchors.fill: parent
                    caffeinateService: caffeinate
                    activeTab: root.previousTab || "HOME"

                    property real _slide: root.activeTab === "SECTIONS" ? 0
                        : root.tabRel("SECTIONS") * (Settings.reduceMotionEnabled ? 0 : 20)
                    opacity: root.activeTab === "SECTIONS" ? 1 : 0
                    enabled: root.activeTab === "SECTIONS"
                    scale: root.activeTab === "SECTIONS" ? 1
                        : (Settings.reduceMotionEnabled ? 1 : 0.96)
                    transformOrigin: Item.Center
                    transform: Translate { x: tabSections._slide }
                    visible: !root.mediaOnlyMode && opacity > 0.001
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on _slide { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }

                    onTabSelected: tab => {
                        root.activeTab = tab;
                    }
                    onCloseRequested: {
                        root.activeTab = root.previousTab || "HOME";
                    }
                    onColorPickerRequested: {
                        root.colorPickerPanelRequested();
                    }
                }

                // ---- Colour popover (header eyedropper, "Popover" mode) ----
                // Atoll attaches a SwiftUI .popover to the eyedropper button; here
                // it hangs under the header's trailing action row.
                ColorPickerPopover {
                    id: colorPopover
                    service: ColorPickerService
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.rightMargin: 34
                    visible: root.colorPopoverOpen
                    onPickRequested: {
                        root.colorPopoverOpen = false;
                        ColorPickerService.pick();
                    }
                    onShowHistoryRequested: {
                        root.colorPopoverOpen = false;
                        root.colorPickerPanelRequested();
                    }
                    onCloseRequested: root.colorPopoverOpen = false
                }

                // ---- Clipboard popover (header clipboard, "Popover" mode) ----
                // Atoll attaches a SwiftUI .popover to the clipboard button; here
                // the card is docked under the header's trailing action row.
                ClipboardPopover {
                    id: clipboardPopover
                    service: ClipboardService
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.rightMargin: 34
                    visible: root.clipboardPopoverOpen
                    onCloseRequested: root.clipboardPopoverOpen = false
                }
            }
        }
    }
    } // Item (content mask host)

    property Process toolProcess: Process {}

    function exec(cmd) {
        toolProcess.command = ["bash", "-c", cmd];
        toolProcess.running = true;
    }

    // ---- Notes: clipboard copy/paste ----
    // NotesView keeps out of Quickshell.Io so the dev harness can load it, so
    // the two clipboard operations live here.
    function copyToClipboard(text) {
        var value = String(text || "");
        if (value === "") return;
        noteCopyProc.pending = value;
        noteCopyProc.running = true;
    }

    property Process noteCopyProc: Process {
        property string pending: ""
        command: ["wl-copy", noteCopyProc.pending]
    }

    // Read the clipboard for the notes pane: an image type wins (written under
    // NotesService's image dir, path reported back), otherwise text.
    function readClipboardForNotes(intoEditor) {
        notePasteProc.intoEditor = intoEditor;
        notePasteProc.running = true;
    }

    property Process notePasteProc: Process {
        property bool intoEditor: false
        command: ["bash", "-c",
            "t=$(wl-paste --list-types 2>/dev/null | grep -Eo 'image/(png|jpeg|gif|webp)' | head -1); " +
            "if [ -n \"$t\" ]; then " +
            "ext=${t#image/}; [ \"$ext\" = jpeg ] && ext=jpg; " +
            "mkdir -p '" + notes.imageDir + "'; " +
            "f='" + notes.imageDir + "/note_'$(date +%s%N)'.'\"$ext\"; " +
            "wl-paste --type \"$t\" > \"$f\" 2>/dev/null && printf 'IMG:%s' \"$f\"; " +
            "elif wl-paste --list-types 2>/dev/null | grep -qi text; then " +
            "wl-paste --no-newline 2>/dev/null | head -c 4096; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = this.text;
                var imagePath = "";
                var text = out;
                if (out.indexOf("IMG:") === 0) {
                    imagePath = out.substring(4).trim();
                    text = "";
                    if (imagePath === "") return;
                }
                notesClipboard.applyClipboard(text, imagePath, notePasteProc.intoEditor);
            }
        }
    }

    // Dev/test control: `quickshell ipc call atoll tab SHELF`.
    IpcHandler {
        target: "atoll"
        function tab(name: string): void {
            collapseTimer.stop();
            root.mediaOnlyMode = false;
            root.mode = "EXPANDED";
            root.activeTab = root.sanitizeTab(name);
            if (name !== "SECTIONS") tabSections.showingToolsSubSheet = false;
        }
        function tools(): void {
            collapseTimer.stop();
            root.mode = "EXPANDED";
            root.activeTab = "SECTIONS";
            tabSections.showingToolsSubSheet = true;
        }
        function switchTab(delta: int): void {
            root.switchTabByOffset(delta);
        }
        function debugTabs(): string {
            var tabs = headerBar.visibleTabs;
            var res = [];
            for (var i = 0; i < tabs.length; i++) res.push(tabs[i].id);
            return "Current: " + root.activeTab + " | Tabs: " + res.join(", ");
        }
        function mediaOnly(): void {
            collapseTimer.stop();
            root.mediaOnlyMode = true;
            root.mode = "EXPANDED";
            root.activeTab = "HOME";
        }
        function toggleLyrics(): void {
            root.mediaLyricsOpen = !root.mediaLyricsOpen;
            if (miniMusicViewLoader.item) {
                miniMusicViewLoader.item.showLyrics = root.mediaLyricsOpen;
            }
        }
        function collapse(): void { root.mode = "COMPACT"; }
        // Dev/test: feed the live terminal session (e.g. termSend "pwd").
        function termSend(line: string): void { TerminalService.send(line); }
        function termRaw(bytes: string): void { TerminalService.writeRaw(bytes); }
        // Dev/test: flip a setting live without editing the file (bypasses restart).
        function devSet(key: string, value: string): void {
            if (value === "true") Settings.set(key, true);
            else if (value === "false") Settings.set(key, false);
            else if (!isNaN(Number(value)) && value !== "") Settings.set(key, Number(value));
            else Settings.set(key, value);
        }
        // Dev/test: inspect the live notification parse + pill geometry.
        function notifProbe(): string {
            return "mediaOnly=" + root.mediaOnlyMode + " | mediaLyrics=" + root.mediaLyricsOpen + " | openH=" + root.openHeight + " | bodyH=" + root.bodyHeight + " | animH=" + root.animatedOpenHeight
                 + " | " + notifService.appName + " | " + notifService.summary + " | "
                 + notifService.body + " | icon=" + notifService.appIcon
                 + " | active=" + notifService.hasActiveNotification
                 + " | pillW=" + compactPill.implicitWidth
                 + " | notifRowW=" + compactPill.notifRowWidth()
                 + " | showMedia=" + compactPill.showMedia
                 + " | mediaVis=" + compactPill.mediaContentVisible
                 + " | clock=[" + compactPill.clockTime + "]"
                 + " | minimalistic=" + Settings.minimalisticUI
                 + " | title=[" + compactPill.title + "]"
                 + " | cam=" + root.cameraAvailable
                 + " | vidInputs=" + mediaDevices.videoInputs.length
                 + " | mirrorColW=" + homeRow.cols.mirror.w
                 + " | expanded=" + root.expanded
                 + " | shape=" + Settings.values.mirrorShape
                 + " | homeRowH=" + homeRow.height
                 + " | homeRowW=" + homeRow.width
                 + " | mediaVisCol=" + homeRow.mediaVisible
                 + " | calVis=" + homeRow.calendarVisible
                 + " | sideLyrics=" + homeRow.sideLyrics
                 + " | mirrorHostH=" + homeMirrorHost.height
                 + " | mirrorVisible=" + homeMirrorHost.visible
                 + " | camShape=" + camMirror.shape
                 + " | camRadius=" + camMirror.cornerRadius
                 + " | camAvail=" + camMirror.cameraAvailable
                 + " | mirrorHostW=" + homeMirrorHost.width
                 + " | homeRowMirror=" + homeRow.mirror
                 + " | homeRowVis=" + homeRow.visible
                 + " | homeRowOp=" + homeRow.opacity
                 + " | activeTab=" + root.activeTab
                 + " | sideWidgetsSide=" + Settings.sideWidgetsSide
                 + " | isLeft=" + quickAccessColumn.isLeft
                 + " | colX=" + quickAccessColumn.x
                 + " | rootW=" + root.width;
        }
    }

    // ── Continuous Hover Corridor between Notch & Quick Access Buttons ──
    Item {
        id: hoverBridge
        readonly property bool isLeft: Settings.sideWidgetsSide === "left"
        x: isLeft ? (-quickAccessColumn.width - 24) : root.width
        width: quickAccessColumn.width + 24
        anchors.top: root.top
        anchors.bottom: quickAccessColumn.bottom
        visible: root.expanded && Settings.atollPinnedWidgets.length > 0
        z: 49

        HoverHandler {
            id: bridgeHover
            onHoveredChanged: {
                if (hovered) {
                    collapseTimer.stop();
                } else if (root.expanded && !root.pointerInNotch && !quickAccessHover.hovered && !root.wantsKeyboard) {
                    collapseTimer.restart();
                }
            }
        }
    }

    // ── Floating Quick-Access Widget Bubble Column (Vorssaint Style) ──
    Column {
        id: quickAccessColumn
        readonly property bool isLeft: Settings.sideWidgetsSide === "left"

        HoverHandler {
            id: quickAccessHover
            onHoveredChanged: {
                if (hovered) {
                    collapseTimer.stop();
                } else if (root.expanded && !root.pointerInNotch && !bridgeHover.hovered && !root.wantsKeyboard) {
                    collapseTimer.restart();
                }
            }
        }

        x: isLeft ? (-width - 14) : (root.width + 14)
        anchors.top: root.top
        anchors.topMargin: root.island ? 4 : 8
        spacing: 8
        visible: root.expanded && Settings.atollPinnedWidgets.length > 0
        opacity: root.contentProgress
        scale: 0.8 + 0.2 * root.contentProgress
        z: 50

        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }

        // Top Drag & Flip Pill (Allows flipping column between Left & Right side of notch)
        Rectangle {
            id: sideFlipPill
            width: 38
            height: 20
            radius: 10
            color: flipMouse.containsMouse ? Qt.rgba(0.24, 0.24, 0.28, 0.95) : Qt.rgba(0.12, 0.12, 0.15, 0.88)
            border.color: flipMouse.containsMouse ? "#0a84ff" : Qt.rgba(1.0, 1.0, 1.0, 0.18)
            border.width: 1

            RowLayout {
                anchors.centerIn: parent
                spacing: 3
                Text {
                    text: quickAccessColumn.isLeft ? "◂" : "▸"
                    font.pixelSize: 8
                    color: "#0a84ff"
                }
                Text {
                    text: "⇄"
                    font.pixelSize: 10
                    font.bold: true
                    color: flipMouse.containsMouse ? "#ffffff" : Qt.rgba(1.0, 1.0, 1.0, 0.75)
                }
            }

            MouseArea {
                id: flipMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                drag.target: sideFlipPill
                drag.axis: Drag.XAxis
                drag.minimumX: quickAccessColumn.isLeft ? -20 : -200
                drag.maximumX: quickAccessColumn.isLeft ? 200 : 20

                onClicked: {
                    Settings.toggleSideWidgetsSide();
                }

                onReleased: {
                    if (quickAccessColumn.isLeft) {
                        if (sideFlipPill.x > 60) Settings.setSideWidgetsSide("right");
                    } else {
                        if (sideFlipPill.x < -60) Settings.setSideWidgetsSide("left");
                    }
                    sideFlipPill.x = 0;
                }
            }
        }

        Repeater {
            model: Settings.atollPinnedWidgets

            Rectangle {
                id: bubbleItem
                required property var modelData
                required property int index

                readonly property bool isCaff: modelData === "CAFFEINE"
                readonly property bool isSelected: !isCaff && root.activeTab === modelData
                readonly property bool isActiveCaff: isCaff && caffeinate.active
                readonly property bool hovered: bubbleMouse.containsMouse
                readonly property bool pressed: bubbleMouse.pressed

                function getIcon(id) {
                    switch(id) {
                        case "HOME": return "house.fill";
                        case "CONTROLS": return "switch.2";
                        case "NOWPLAYING": return "music.note";
                        case "SHELF": return "tray.fill";
                        case "TERMINAL": return "apple.terminal";
                        case "CAFFEINE": return (caffeinate && caffeinate.active) ? "cup.and.saucer.fill" : "cup.and.saucer";
                        case "COLORPICKER": return "eyedropper";
                        case "CAPTURE": return "camera";
                        case "RECORD": return "record.circle";
                        case "TOOLS": return "wand.and.stars";
                        case "TIMER": return "timer";
                        case "STATS": return "speedometer";
                        case "USAGE": return "chart.bar.doc.horizontal";
                        case "CHAT": return "quote.bubble";
                        case "NOTES": return "note.text";
                        case "CLIPBOARD": return "doc.on.clipboard";
                        case "DOWNLOADS": return "arrow.down.circle";
                        case "SNIPPETS": return "doc.on.doc";
                        case "SCRATCHPAD": return "doc.richtext";
                        case "TELEPROMPTER": return "mic.fill";
                        default: return "app";
                    }
                }

                width: 38
                height: 38
                radius: 19
                color: isSelected
                    ? Qt.rgba(0.24, 0.24, 0.28, 0.96)
                    : (isActiveCaff
                        ? Qt.rgba(0.28, 0.20, 0.08, 0.96)
                        : (hovered ? Qt.rgba(0.18, 0.18, 0.22, 0.94) : Qt.rgba(0.09, 0.09, 0.11, 0.92)))
                border.color: isSelected
                    ? (Settings.accent || "#0a84ff")
                    : (isActiveCaff
                        ? "#ff9f0a"
                        : (hovered ? Qt.rgba(1.0, 1.0, 1.0, 0.35) : Qt.rgba(1.0, 1.0, 1.0, 0.14)))
                border.width: (isSelected || isActiveCaff) ? 1.5 : 1

                scale: pressed ? 0.92 : (hovered ? 1.06 : 1.0)
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                SvgIcon {
                    anchors.centerIn: parent
                    iconName: bubbleItem.getIcon(bubbleItem.modelData)
                    size: 16
                    color: bubbleItem.isSelected ? "#ffffff"
                        : (bubbleItem.isActiveCaff ? "#ff9f0a" : (bubbleItem.hovered ? "#ffffff" : "#a1a1a6"))
                }

                MouseArea {
                    id: bubbleMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    drag.target: bubbleItem
                    drag.axis: Drag.XAndYAxis
                    drag.minimumX: quickAccessColumn.isLeft ? -40 : -260
                    drag.maximumX: quickAccessColumn.isLeft ? 260 : 40
                    drag.minimumY: -60
                    drag.maximumY: 60

                    property int startIndex: index

                    onReleased: {
                        if (quickAccessColumn.isLeft) {
                            if (bubbleItem.x > 140) {
                                // Dragged across the screen to right side!
                                Settings.setSideWidgetsSide("right");
                            } else if (bubbleItem.x > 25) {
                                // Dragged inward back to notch! Unpin!
                                Settings.toggleAtollPinnedWidget(bubbleItem.modelData);
                            }
                        } else {
                            if (bubbleItem.x < -140) {
                                // Dragged across the screen to left side!
                                Settings.setSideWidgetsSide("left");
                            } else if (bubbleItem.x < -25) {
                                // Dragged inward back to notch! Unpin!
                                Settings.toggleAtollPinnedWidget(bubbleItem.modelData);
                            }
                        }

                        // Vertical hold-and-drag reordering
                        var yDelta = Math.round(bubbleItem.y / (bubbleItem.height + 8));
                        if (yDelta !== 0) {
                            var targetIdx = startIndex + yDelta;
                            if (targetIdx >= 0 && targetIdx < Settings.atollPinnedWidgets.length) {
                                Settings.movePinnedWidget(startIndex, targetIdx);
                            }
                        }

                        bubbleItem.x = 0;
                        bubbleItem.y = 0;
                    }

                    onClicked: {
                        if (bubbleItem.isCaff) {
                            caffeinate.toggle();
                        } else if (bubbleItem.modelData === "COLORPICKER") {
                            root.colorPickerPanelRequested();
                        } else if (bubbleItem.modelData === "CAPTURE") {
                            Quickshell.execDetached(["bash", "-c", "grim ~/Pictures/Screenshot_$(date +%Y%m%d_%H%M%S).png"]);
                        } else if (bubbleItem.modelData === "RECORD") {
                            Quickshell.execDetached(["bash", "-c", "wf-recorder -f ~/Videos/Record_$(date +%Y%m%d_%H%M%S).mp4 2>/dev/null"]);
                        } else if (bubbleItem.modelData === "TOOLS") {
                            root.activeTab = "SECTIONS";
                            tabSections.showingToolsSubSheet = true;
                        } else if (bubbleItem.modelData === "NOWPLAYING") {
                            root.extrasOpen = false;
                            root.galleryOpen = false;
                            root.activeTab = "HOME";
                        } else {
                            root.extrasOpen = false;
                            root.galleryOpen = false;
                            root.activeTab = bubbleItem.modelData;
                        }
                    }
                }
            }
        }
    }
}
