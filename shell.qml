import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Mpris
import inir.modules.mediaControls as InirMedia
import stage as Stage
import "theme"
import "components"
import "services"
import "modules/dock/ii" as IiDock
import "modules/macshell" as MacShell
import "modules/macshell/lock" as MacLock
import Ryoku.Ui.Singletons

ShellRoot {
    id: shellRoot

    property var activeAtollNotch: null
    property var atollNotchItem: null
    property bool fakeLockOpen: false
    property string faceIdState: "idle"
    onFaceIdStateChanged: {
        if (faceIdState === "success") successCollapseTimer.restart();
        else successCollapseTimer.stop();
    }
    Timer {
        id: successCollapseTimer
        interval: 1700  // Glance NotchOverlayController.successHoldDuration
        onTriggered: shellRoot.faceIdState = "idle"
    }
    property bool macOverviewOpen: false
    property bool macOverviewAll: false

    AtollFonts { id: atollFonts }

    // Lazy-loaded utility windows (0 MB RAM until opened)
    property bool loadSettingsWin: false
    property var _pendingSettingsFn: null
    function withSettingsWin(fn) {
        if (settingsLoader.item) { fn(settingsLoader.item); return; }
        _pendingSettingsFn = fn;
        loadSettingsWin = true;
    }
    Loader {
        id: settingsLoader
        active: shellRoot.loadSettingsWin
        asynchronous: true
        sourceComponent: Component { SettingsWindow {} }
        onLoaded: {
            if (shellRoot._pendingSettingsFn) {
                var fn = shellRoot._pendingSettingsFn;
                shellRoot._pendingSettingsFn = null;
                fn(item);
            }
        }
    }
    QtObject {
        id: settingsWindow
        function open(t) { shellRoot.withSettingsWin(function (w) { if (t) w.currentTab = t; w.open(); }); }
        function close() { if (settingsLoader.item) settingsLoader.item.close(); }
        function toggle() { shellRoot.withSettingsWin(function (w) { w.toggle(); }); }
    }
    IpcHandler {
        target: "settings"
        function toggle(): void { settingsWindow.toggle(); }
        function open(): void { settingsWindow.open(); }
        function close(): void { settingsWindow.close(); }
        function show(): void { settingsWindow.open(); }
        function tab(id: string): void { if (id !== "") shellRoot.withSettingsWin(function (w) { w.currentTab = id; }); }
        function search(text: string): void { shellRoot.withSettingsWin(function (w) { w.searchText = text; }); }
        function scroll(y: real): void { if (settingsLoader.item) settingsLoader.item.detailFlick && (settingsLoader.item.detailFlick.contentY = y); }
    }

    property bool loadColorPickerWin: false
    property var _pendingColorFn: null
    function withColorPickerWin(fn) {
        if (colorPickerLoader.item) { fn(colorPickerLoader.item); return; }
        _pendingColorFn = fn;
        loadColorPickerWin = true;
    }
    Loader {
        id: colorPickerLoader
        active: shellRoot.loadColorPickerWin
        asynchronous: true
        sourceComponent: Component { ColorPickerWindow {} }
        onLoaded: {
            if (shellRoot._pendingColorFn) {
                var fn = shellRoot._pendingColorFn;
                shellRoot._pendingColorFn = null;
                fn(item);
            }
        }
    }
    QtObject {
        id: colorPickerWindow
        function open() { shellRoot.withColorPickerWin(function (w) { w.open(); }); }
        function close() { if (colorPickerLoader.item) colorPickerLoader.item.close(); }
        function toggle() { shellRoot.withColorPickerWin(function (w) { w.toggle(); }); }
    }
    IpcHandler {
        target: "colorpicker"
        function toggle(): void { colorPickerWindow.toggle(); }
        function open(): void { colorPickerWindow.open(); }
        function close(): void { colorPickerWindow.close(); }
        function pick(): void { ColorPickerService.pick(); }
        function cancel(): void { ColorPickerService.cancelPick(); }
        function commit(): void { ColorPickerService.commitPick(); }
        function clear(): void { ColorPickerService.clearHistory(); }
    }

    // Full-screen pick overlay: lazy-loaded only while actively picking.
    Loader {
        active: ColorPickerService.overlayVisible
        sourceComponent: Component { ColorPickOverlay {} }
    }

    property bool loadClipboardWin: false
    property var _pendingClipFn: null
    function withClipboardWin(fn) {
        if (clipboardLoader.item) { fn(clipboardLoader.item); return; }
        _pendingClipFn = fn;
        loadClipboardWin = true;
    }
    Loader {
        id: clipboardLoader
        active: shellRoot.loadClipboardWin
        asynchronous: true
        sourceComponent: Component { ClipboardPanelWindow {} }
        onLoaded: {
            if (shellRoot._pendingClipFn) {
                var fn = shellRoot._pendingClipFn;
                shellRoot._pendingClipFn = null;
                fn(item);
            }
        }
    }
    QtObject {
        id: clipboardPanelWindow
        function open() { shellRoot.withClipboardWin(function (w) { w.open(); }); }
        function close() { if (clipboardLoader.item) clipboardLoader.item.close(); }
        function toggle() { shellRoot.withClipboardWin(function (w) { w.toggle(); }); }
    }
    IpcHandler {
        target: "clipboard"
        function toggle(): void { clipboardPanelWindow.toggle(); }
        function open(): void { clipboardPanelWindow.open(); }
        function close(): void { clipboardPanelWindow.close(); }
    }

    // General > "Launch at login": keeps the autostart entry in sync with the
    // setting.
    AutostartService {
        id: autostart
        // The settings file loads asynchronously, so react to the value rather
        // than sampling it once at startup.
        property bool desired: Settings.values.launchAtLogin === true
        onDesiredChanged: apply(desired)
        Component.onCompleted: apply(desired)
    }

    Connections {
        target: Settings
        function onChanged(key) {
            if (key === "launchAtLogin") autostart.apply(Settings.values.launchAtLogin === true);
        }
        function onFaceEnrollRequested(name) {
            var n = shellRoot.atollNotchItem || shellRoot.activeAtollNotch;
            if (n) {
                n.faceEnrollName = (name && name.length > 0) ? name : "User";
                n.faceEnrollOpen = true;
                n.mode = "EXPANDED";
            }
        }
    }

    // Display selection (Settings > General > Displays):
    //   preferredScreen  - a monitor name; empty = automatic
    //   showOnAllDisplays- one island per monitor
    //   otherwise        - a single island on the preferred / first monitor
    function targetScreens() {
        var screens = Quickshell.screens;
        if (!screens || screens.length === 0) return [];
        var pref = Settings.preferredScreen;
        if (pref !== "") {
            var matched = screens.filter(function (s) { return s.name === pref; });
            if (matched.length > 0) return matched;
        }
        if (Settings.showOnAllDisplays) return screens;
        return [screens[0]];
    }

    Variants {
        model: shellRoot.targetScreens()

        PanelWindow {
            id: panelWindow
            required property var modelData

            screen: modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            property int _rev: 0

            Connections {
                target: (typeof ToplevelManager !== "undefined") ? ToplevelManager : null
                function onActiveToplevelChanged() { panelWindow._rev++; }
            }

            Connections {
                target: (typeof ToplevelManager !== "undefined" && ToplevelManager.toplevels) ? ToplevelManager.toplevels : null
                function onValuesChanged() { panelWindow._rev++; }
            }

            Timer {
                interval: 10000
                running: true
                repeat: true
                onTriggered: panelWindow._rev++
            }

            readonly property var activeOutputWorkspaces: {
                const dummy = panelWindow._rev;
                const screenName = String(panelWindow.screen?.name ?? "");
                return (typeof Wm !== "undefined" && Wm && Wm.workspaces)
                    ? (Wm.workspaces ?? []).filter(workspace =>
                        workspace.active === true
                            && (String(workspace.output ?? "") === screenName
                                || (String(workspace.output ?? "") === ""
                                    && screenName === String(Wm.focusedOutput ?? ""))))
                    : [];
            }

            readonly property bool hasFullscreen: {
                const dummy = panelWindow._rev;
                const sName = String(panelWindow.screen?.name ?? "");

                // 1. ToplevelManager active window fullscreen
                if (typeof ToplevelManager !== "undefined") {
                    const active = ToplevelManager.activeToplevel;
                    if (active && (active.fullscreen || active.state?.fullscreen)) {
                        if (!active.screens || active.screens.length === 0 || active.screens.some(s => s && String(s.name) === sName))
                            return true;
                    }
                    const tls = ToplevelManager.toplevels?.values ?? [];
                    for (let i = 0; i < tls.length; i++) {
                        const tl = tls[i];
                        if (tl && (tl.fullscreen || tl.state?.fullscreen) && tl.activated) {
                            if (!tl.screens || tl.screens.length === 0 || tl.screens.some(s => s && String(s.name) === sName))
                                return true;
                        }
                    }
                }

                // 2. Wm.outputHasFullscreen
                if (typeof Wm !== "undefined" && Wm && Wm.outputHasFullscreen) {
                    if (Wm.outputHasFullscreen(sName))
                        return true;
                }

                // 3. activeOutputWorkspaces
                if (panelWindow.activeOutputWorkspaces.some(workspace => workspace.fullscreen === true))
                    return true;

                return false;
            }

            readonly property bool shouldHideForFullscreen: Settings.hideNotchInFullscreen && hasFullscreen && !(panelWindow.activeNotchItem && panelWindow.activeNotchItem.expanded)
            readonly property string notchHideMode: Settings.notchHideMode || "none"
            readonly property bool isMediaPlaying: Mpris.players.values.some(p => p && p.playbackState === MprisPlaybackState.Playing)
            readonly property bool isNotchAlwaysHidden: notchHideMode === "always"
            readonly property bool isNotchAutoHide: notchHideMode === "autohide"
            readonly property bool isNotchDodge: notchHideMode === "dodge"

            property bool notchDodgeBlocked: false
            property bool notchGraceActive: false

            Timer {
                id: notchHideGrace
                interval: 650
                onTriggered: panelWindow.notchGraceActive = false
            }

            Timer {
                interval: 550
                repeat: true
                running: panelWindow.isNotchDodge && !panelWindow.shouldHideForFullscreen
                triggeredOnStart: true
                onTriggered: {
                    if (!notchDodgeProc.running) notchDodgeProc.running = true;
                }
            }

            Process {
                id: notchDodgeProc
                command: ["sh", "-c", "hyprctl -j activeworkspace; echo '---'; hyprctl -j clients"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        try {
                            var parts = text.split("---");
                            var aw = parts[0] ? JSON.parse(parts[0].trim()) : null;
                            var wsId = aw && aw.id ? aw.id : -1;
                            var clients = parts[1] ? JSON.parse(parts[1].trim()) : [];
                            var nw = panelWindow.activeNotchItem ? Math.max(160, panelWindow.activeNotchItem.width) : 200;
                            var nLeft = (panelWindow.width - nw) / 2;
                            var nRight = nLeft + nw;
                            var blocked = false;
                            for (var i = 0; i < clients.length; i++) {
                                var c = clients[i];
                                if (!c || !c.mapped || c.hidden || !c.workspace || c.workspace.id !== wsId) continue;
                                var x = c.at ? c.at[0] : 0;
                                var y = c.at ? c.at[1] : 0;
                                var w = c.size ? c.size[0] : 0;
                                if (y < 44 && x < nRight && (x + w) > nLeft) {
                                    blocked = true;
                                    break;
                                }
                            }
                            panelWindow.notchDodgeBlocked = blocked;
                        } catch (e) {}
                    }
                }
            }

            readonly property bool notchExpandedOrPinned: !!(panelWindow.activeNotchItem && panelWindow.activeNotchItem.expanded) || (Settings.notchDesign === "vorssaint" && Settings.vorssaintPinned)
            readonly property bool notchRevealed: {
                if (shellRoot.faceIdState !== "idle") return true;
                if (shouldHideForFullscreen) return false;
                if (notchExpandedOrPinned || notchHover.hovered || notchGraceActive) return true;
                if (Settings.showNotchOnlyWhenMediaPlaying && !isMediaPlaying) return false;
                if (isNotchAlwaysHidden || isNotchAutoHide) return false;
                if (isNotchDodge) return !notchDodgeBlocked;
                return true;
            }

            property real notchRevealProg: notchRevealed ? 1.0 : 0.0
            Behavior on notchRevealProg {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }

            property bool _notchRaiseTick: false
            Timer {
                id: notchRaiseTimer
                interval: 50
                onTriggered: panelWindow._notchRaiseTick = false
            }
            Connections {
                target: shellRoot
                function onFakeLockOpenChanged() {
                    if (shellRoot.fakeLockOpen) {
                        panelWindow._notchRaiseTick = true;
                        notchRaiseTimer.restart();
                    }
                }
            }

            visible: !shouldHideForFullscreen && !_notchRaiseTick

            readonly property var activeNotchItem: (atollNotch && atollNotch.faceEnrollOpen) ? atollNotch : (Settings.notchDesign === "cyclop" ? cyclopNotch : (Settings.notchDesign === "vorssaint" ? vorssaintNotch : atollNotch))

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "atoll-notch"
            WlrLayershell.exclusiveZone: -1
            WlrLayershell.keyboardFocus: (panelWindow.activeNotchItem && panelWindow.activeNotchItem.wantsKeyboard)
                ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            Item {
                id: inputRegion
                x: (panelWindow.width - width) / 2
                y: 0
                width: panelWindow.shouldHideForFullscreen ? 0 : (!panelWindow.notchRevealed ? 260 : (Settings.extendHoverArea ? Math.max((panelWindow.activeNotchItem ? panelWindow.activeNotchItem.width : 200) + 240, 700) : (panelWindow.activeNotchItem ? (panelWindow.activeNotchItem.expanded ? panelWindow.activeNotchItem.width + 160 : panelWindow.activeNotchItem.width) : 200)))
                height: panelWindow.shouldHideForFullscreen ? 0 : (!panelWindow.notchRevealed ? 8 : (Settings.extendHoverArea ? Math.max((panelWindow.activeNotchItem ? panelWindow.activeNotchItem.y + panelWindow.activeNotchItem.height : 34), 56) : (panelWindow.activeNotchItem ? (panelWindow.activeNotchItem.expanded ? panelWindow.activeNotchItem.y + panelWindow.activeNotchItem.height + 20 : panelWindow.activeNotchItem.y + panelWindow.activeNotchItem.height) : 34)))

                HoverHandler {
                    id: notchHover
                    onHoveredChanged: {
                        if (hovered) {
                            notchHideGrace.stop();
                            panelWindow.notchGraceActive = true;
                        } else if (panelWindow.isNotchAlwaysHidden || panelWindow.isNotchAutoHide || panelWindow.isNotchDodge || (Settings.showNotchOnlyWhenMediaPlaying && !panelWindow.isMediaPlaying)) {
                            notchHideGrace.restart();
                        } else {
                            panelWindow.notchGraceActive = false;
                        }
                    }
                }
            }

            Item {
                id: fullRegionItem
                anchors.fill: parent
            }

            // Click outside dismisser: closes notch on click outside (except on notch or side widget bubbles)
            MouseArea {
                id: outsideDismissArea
                anchors.fill: parent
                visible: panelWindow.activeNotchItem && panelWindow.activeNotchItem.expanded && !Settings.vorssaintPinned
                z: 0

                onPressed: {
                    if (Settings.notchDesign === "vorssaint") {
                        Settings.setVorssaintExpanded(false);
                        Settings.setVorssaintShowingSections(false);
                    } else if (Settings.notchDesign === "cyclop" && cyclopLoader.item) {
                        cyclopLoader.item.close();
                    }
                }
            }

            mask: Region {
                item: inputRegion
            }

            // Atoll Classic Notch Engine
            NotchContainer {
                id: atollNotch
                visible: true
                z: 10
                opacity: panelWindow.notchRevealProg
                transform: Translate { y: -44 * (1.0 - panelWindow.notchRevealProg) }
                presentation: Settings.displayStyle === "floating" ? "island"
                            : (Settings.displayStyle === "menuBar" ? "menuBar" : "notch")
                anchors.top: parent.top
                anchors.topMargin: presentation === "island" ? Atoll.islandTopOffset : 0
                anchors.horizontalCenter: parent.horizontalCenter
                faceIdState: shellRoot.faceIdState
                lockScreenActive: shellRoot.fakeLockOpen
                onSettingsRequested: settingsWindow.open()
                onColorPickerPanelRequested: colorPickerWindow.toggle()
                onClipboardPanelRequested: clipboardPanelWindow.toggle()
                Component.onCompleted: {
                    shellRoot.activeAtollNotch = this;
                    shellRoot.atollNotchItem = this;
                }
            }
        }
    }

    // Shared Liquid Glass backdrop hub (MacShell refraction engine for Dock + Top Bar + Control Center)
    MacShell.MacGlassHub {
        id: macGlassHub
        onOverviewToggleRequested: {
            shellRoot.macOverviewAll = false;
            shellRoot.macOverviewOpen = !shellRoot.macOverviewOpen;
        }
    }

    // macOS Mission Control / KDE-style Fullscreen Overview (lazy-loaded)
    property bool macOverviewKeepAlive: false
    Timer {
        id: macOverviewKeepAliveTimer
        interval: 20000
        onTriggered: shellRoot.macOverviewKeepAlive = false
    }
    onMacOverviewOpenChanged: {
        if (macOverviewOpen) {
            macOverviewKeepAliveTimer.stop();
            macOverviewKeepAlive = true;
        } else {
            macOverviewKeepAliveTimer.restart();
        }
    }
    Loader {
        id: macOverviewLoader
        active: shellRoot.macOverviewOpen || shellRoot.macOverviewKeepAlive
        asynchronous: true
        sourceComponent: Component {
            MacShell.MacOverview {
                hub: macGlassHub
                open: shellRoot.macOverviewOpen
                allDesktops: shellRoot.macOverviewAll
                onCloseRequested: shellRoot.macOverviewOpen = false
            }
        }
    }

    // macOS Stage Manager left-side live 3D-tilted window switcher (lazy-loaded)
    Loader {
        id: macStageManagerLoader
        active: macGlassHub.stageManagerOn
        asynchronous: true
        sourceComponent: Component {
            MacShell.MacStageManager {
                hub: macGlassHub
                enabled: macGlassHub.stageManagerOn
            }
        }
    }

    IpcHandler {
        target: "stagemanager"
        function open(): void { macGlassHub.stageManagerOn = true; }
        function close(): void { macGlassHub.stageManagerOn = false; }
        function toggle(): void { macGlassHub.stageManagerOn = !macGlassHub.stageManagerOn; }
    }

    IpcHandler {
        target: "overview"
        function open(): void { shellRoot.macOverviewAll = false; shellRoot.macOverviewOpen = true; }
        function all(): void { shellRoot.macOverviewAll = true; shellRoot.macOverviewOpen = true; }
        function close(): void { shellRoot.macOverviewOpen = false; }
        function toggle(): void {
            if (shellRoot.macOverviewOpen && !shellRoot.macOverviewAll) {
                shellRoot.macOverviewOpen = false;
            } else {
                shellRoot.macOverviewAll = false;
                shellRoot.macOverviewOpen = true;
            }
        }
        function toggleAll(): void {
            if (shellRoot.macOverviewOpen && shellRoot.macOverviewAll) {
                shellRoot.macOverviewOpen = false;
            } else {
                shellRoot.macOverviewAll = true;
                shellRoot.macOverviewOpen = true;
            }
        }
    }

    // Ported MacShell Top Menu Bar, Control Center & Spotlight
    Loader {
        active: Settings.macBarEnabled
        sourceComponent: Component {
            MacShell.MacBar {
                hub: macGlassHub
                notificationsEnabled: Settings.macBarNotifications
                onLockRequested: shellRoot.fakeLockOpen = true
                Component.onCompleted: macGlassHub.bar = this
            }
        }
    }

    // Ported MacShell Desktop Liquid Glass Widgets + Edit Widgets Gallery
    MacShell.MacWidgets {
        id: macWidgets
        hub: macGlassHub
        Component.onCompleted: macGlassHub.widgets = this
    }

    // Complete vsoultann/MacShell Suite (1:1 direct port, heavy apps lazy-loaded on demand)
    MacShell.Desktop {
        id: macDesktop
        hub: macGlassHub
        Component.onCompleted: macGlassHub.desktop = this
    }
    property bool loadFinder: false
    property bool loadClock: false
    property bool loadAppStore: false
    property bool loadPhotos: false
    property bool loadAirDrop: false
    property bool loadPreview: false
    property bool loadReminders: false
    property bool loadInstaller: false
    property bool loadAbout: false
    property bool liveDrawRequested: false

    Connections {
        target: macGlassHub
        function onAppRequested(name) {
            if (name === "finder") shellRoot.loadFinder = true;
            else if (name === "clock") shellRoot.loadClock = true;
            else if (name === "appstore") shellRoot.loadAppStore = true;
            else if (name === "photos") shellRoot.loadPhotos = true;
            else if (name === "airdrop") shellRoot.loadAirDrop = true;
            else if (name === "preview") shellRoot.loadPreview = true;
            else if (name === "reminders") shellRoot.loadReminders = true;
            else if (name === "installer") shellRoot.loadInstaller = true;
            else if (name === "about") shellRoot.loadAbout = true;
        }
    }

    Loader {
        active: shellRoot.loadFinder
        asynchronous: true
        sourceComponent: Component {
            MacShell.Files {
                hub: macGlassHub
                Component.onCompleted: {
                    macGlassHub.player = this.player;
                    macGlassHub.notifyAppLoaded("finder", this);
                }
            }
        }
    }
    Loader {
        active: shellRoot.loadClock
        asynchronous: true
        sourceComponent: Component {
            MacShell.ClockApp {
                hub: macGlassHub
                Component.onCompleted: macGlassHub.notifyAppLoaded("clock", this)
            }
        }
    }
    Loader {
        active: shellRoot.loadAppStore
        asynchronous: true
        sourceComponent: Component {
            MacShell.AppStore {
                hub: macGlassHub
                Component.onCompleted: macGlassHub.notifyAppLoaded("appstore", this)
            }
        }
    }
    Loader {
        active: shellRoot.loadPhotos
        asynchronous: true
        sourceComponent: Component {
            MacShell.Photos {
                hub: macGlassHub
                Component.onCompleted: macGlassHub.notifyAppLoaded("photos", this)
            }
        }
    }
    Loader {
        active: shellRoot.loadAirDrop
        asynchronous: true
        sourceComponent: Component {
            MacShell.AirDrop {
                hub: macGlassHub
                Component.onCompleted: macGlassHub.notifyAppLoaded("airdrop", this)
            }
        }
    }
    Loader {
        active: shellRoot.loadPreview
        asynchronous: true
        sourceComponent: Component {
            MacShell.Preview {
                hub: macGlassHub
                Component.onCompleted: macGlassHub.notifyAppLoaded("preview", this)
            }
        }
    }
    Loader {
        active: shellRoot.loadReminders
        asynchronous: true
        sourceComponent: Component {
            MacShell.Reminders {
                hub: macGlassHub
                Component.onCompleted: macGlassHub.notifyAppLoaded("reminders", this)
            }
        }
    }
    MacShell.MinimizeFx {
        id: macMinFx
        hub: macGlassHub
        effect: macGlassHub.dock ? macGlassHub.dock.minimizeEffect : "genie"
        speed: Math.max(0.85, macGlassHub.dock ? macGlassHub.dock.minimizeSecs : 0.85)
        Component.onCompleted: macGlassHub.minFx = this
    }
    MacShell.Polkit {
        id: macPolkit
        hub: macGlassHub
    }
    Loader {
        active: shellRoot.loadInstaller
        asynchronous: true
        sourceComponent: Component {
            MacShell.Installer {
                hub: macGlassHub
                Component.onCompleted: macGlassHub.notifyAppLoaded("installer", this)
            }
        }
    }
    Loader {
        active: shellRoot.loadAbout
        asynchronous: true
        sourceComponent: Component {
            MacShell.AboutApp {
                hub: macGlassHub
                Component.onCompleted: macGlassHub.notifyAppLoaded("about", this)
            }
        }
    }

    IpcHandler { target: "about";     function open(): void { macGlassHub.withApp("about", function (a) { a.open(); }); } function close(): void { if (macGlassHub.about) macGlassHub.about.close(); } function toggle(): void { macGlassHub.withApp("about", function (a) { a.toggle(); }); } }
    IpcHandler { target: "deps";      function open(): void { macGlassHub.withApp("installer", function (i) { i.open(); }); } }
    IpcHandler { target: "clock";     function open(): void { macGlassHub.withApp("clock", function (c) { c.open(); }); } function tab(name: string): void { macGlassHub.withApp("clock", function (c) { c.open(name); }); } function stop(): void { if (macGlassHub.clock) macGlassHub.clock.stopRing(); } function snooze(): void { if (macGlassHub.clock) macGlassHub.clock.snooze(); } }
    IpcHandler { target: "preview";   function open(p: string): void { macGlassHub.withApp("preview", function (pv) { pv.open(p); }); } function next(): void { if (macGlassHub.preview) macGlassHub.preview.show(macGlassHub.preview.index + 1); } function prev(): void { if (macGlassHub.preview) macGlassHub.preview.show(macGlassHub.preview.index - 1); } }
    IpcHandler { target: "airdrop";   function open(): void { macGlassHub.withApp("airdrop", function (a) { a.open(); }); } function stage(path: string): void { macGlassHub.withApp("airdrop", function (a) { a.stagePaths(a.pending.concat([path])); }); } function clear(): void { if (macGlassHub.airdrop) macGlassHub.airdrop.pending = []; } function pick(): void { macGlassHub.withApp("airdrop", function (a) { a.open(); macGlassHub.withApp("finder", function (f) { f.chooseFiles(function (files) { a.stagePaths(files); }, "Send with AirDrop"); }); }); } }
    IpcHandler { target: "desktop";   function toggle(): void { if (macGlassHub.dock) macGlassHub.dock.desktopIcons = !macGlassHub.dock.desktopIcons; } function refresh(): void { macDesktop.scan(); } }
    IpcHandler { target: "player";    function play(src: string): void { macGlassHub.withApp("player", function (pl) { pl.play(src); }); } function youtube(url: string): void { macGlassHub.withApp("player", function (pl) { pl.playYoutube(url, "Video"); }); } }
    IpcHandler { target: "window";    function minimize(): void { macGlassHub.minimizeActive(); } function minimizetitle(title: string): void { macGlassHub.minimizeWindow(title); } function effect(name: string): void { if (macGlassHub.dock && ["genie", "fade", "instant"].indexOf(name) >= 0) macGlassHub.dock.minimizeEffect = name; } function restore(addr: string): void { macGlassHub.restoreAddr(addr); } function restorelast(): void { macGlassHub.restoreLast(); } }
    IpcHandler { target: "finder";    function open(): void { macGlassHub.withApp("finder", function (f) { f.open(""); }); } function folder(p: string): void { macGlassHub.withApp("finder", function (f) { f.open(p); }); } }
    IpcHandler { target: "photos";    function open(): void { macGlassHub.withApp("photos", function (p) { p.open(); }); } function folder(p: string): void { macGlassHub.withApp("photos", function (p) { p.open(p); }); } }
    IpcHandler { target: "appstore";  function open(): void { macGlassHub.withApp("appstore", function (s) { s.open(); }); } function page(p: string): void { macGlassHub.withApp("appstore", function (s) { s.open(p); }); } function search(q: string): void { macGlassHub.withApp("appstore", function (s) { s.open("search"); s.query = q; }); } }
    IpcHandler { target: "reminders"; function open(): void { macGlassHub.withApp("reminders", function (r) { r.open(); }); } }

    // Secondary / Fake macOS Tahoe Liquid Glass Lock Screen (zero conflict with Ryoku hyprlock)
    Loader {
        id: fakeLockLoader
        active: shellRoot.fakeLockOpen
        asynchronous: true
        sourceComponent: Component {
            MacLock.FakeLockOverlay {
                hub: macGlassHub
                onFaceIdStateUpdated: (st) => { shellRoot.faceIdState = st; }
                onCloseRequested: {
                    if (shellRoot.faceIdState !== "success") {
                        shellRoot.faceIdState = "idle";
                    }
                    shellRoot.fakeLockOpen = false;
                }
            }
        }
    }

    IpcHandler {
        target: "maclock"
        function open(): void { shellRoot.fakeLockOpen = true; }
        function close(): void { shellRoot.fakeLockOpen = false; }
        function toggle(): void { shellRoot.fakeLockOpen = !shellRoot.fakeLockOpen; }
    }

    // Authentic 1:1 "ii" Dock from Ryoku with MacShell Liquid Glass + all original widgets
    Loader {
        active: Settings.dockEnabled && Settings.dockStyle === "ii"
        sourceComponent: Component {
            IiDock.Dock {
                glassHub: macGlassHub
            }
        }
    }

    // Authentic 1:1 MacShell Dock (selectable via Settings -> Dock -> MacShell)
    Loader {
        active: Settings.dockEnabled && Settings.dockStyle === "macshell"
        sourceComponent: Component {
            MacShell.MacDock {
                hub: macGlassHub
                Component.onCompleted: macGlassHub.dock = this
            }
        }
    }

    // Atoll Native Dock (macOS Liquid Glass / Python Style)
    Variants {
        model: (Settings.dockEnabled && Settings.dockStyle !== "ii" && Settings.dockStyle !== "macshell") ? shellRoot.targetScreens() : []

        AtollDock {
            required property var modelData
            targetScreen: modelData
        }
    }

    // Live Draw (Screen Annotation overlay, pen tray and drawing canvas — lazy-loaded)
    Loader {
        active: Settings.dockEnableLiveDraw || shellRoot.liveDrawRequested
        asynchronous: true
        sourceComponent: Component {
            Variants {
                model: Quickshell.screens

                IiDock.LiveDrawWindow {
                    required property var modelData
                    screen: modelData
                }
            }
        }
    }

    IpcHandler {
        target: "media"
        function toggle() { IiDock.GlobalStates.mediaControlsOpen = !IiDock.GlobalStates.mediaControlsOpen; }
        function open() { IiDock.GlobalStates.mediaControlsOpen = true; }
        function close() { IiDock.GlobalStates.mediaControlsOpen = false; }
    }

    IpcHandler {
        target: "notch"
        function toggle() {
            if (shellRoot.activeAtollNotch) {
                shellRoot.activeAtollNotch.mode = shellRoot.activeAtollNotch.expanded ? "COMPACT" : "EXPANDED";
            }
        }
        function open() {
            if (shellRoot.activeAtollNotch) {
                shellRoot.activeAtollNotch.mode = "EXPANDED";
            }
        }
        function close() {
            if (shellRoot.activeAtollNotch) {
                shellRoot.activeAtollNotch.mode = "COMPACT";
            }
        }
        function tab(name: string) {
            if (shellRoot.activeAtollNotch) {
                shellRoot.activeAtollNotch.mode = "EXPANDED";
                shellRoot.activeAtollNotch.activeTab = name;
            }
        }
        function gallery() {
            if (shellRoot.activeAtollNotch) {
                shellRoot.activeAtollNotch.mode = "EXPANDED";
                if (shellRoot.activeAtollNotch.activeTab === "SECTIONS") {
                    shellRoot.activeAtollNotch.activeTab = shellRoot.activeAtollNotch.previousTab || "HOME";
                } else {
                    shellRoot.activeAtollNotch.previousTab = shellRoot.activeAtollNotch.activeTab;
                    shellRoot.activeAtollNotch.activeTab = "SECTIONS";
                }
            }
        }
        function sections() {
            if (shellRoot.activeAtollNotch) {
                shellRoot.activeAtollNotch.mode = "EXPANDED";
                shellRoot.activeAtollNotch.activeTab = "SECTIONS";
            }
        }
        function faceEnroll(name: string) {
            var n = shellRoot.atollNotchItem || shellRoot.activeAtollNotch;
            if (n) {
                n.faceEnrollName = (name && name.length > 0) ? name : "User";
                n.faceEnrollOpen = true;
                n.mode = "EXPANDED";
            }
        }
        function faceEnrollClose() {
            var n = shellRoot.atollNotchItem || shellRoot.activeAtollNotch;
            if (n) {
                n.faceEnrollOpen = false;
                n.mode = "COMPACT";
            }
        }
    }

    IpcHandler {
        target: "draw"
        function toggle() { shellRoot.liveDrawRequested = true; Qt.callLater(() => IiDock.LiveDraw.toggle()); }
        function open() { shellRoot.liveDrawRequested = true; Qt.callLater(() => IiDock.LiveDraw.open()); }
        function close() { IiDock.LiveDraw.close(); }
        function clear() { IiDock.LiveDraw.clearAll(); }
    }

    IpcHandler {
        target: "liquidglass"
        function toggle() {
            var next = !macGlassHub.liquidGlassEnabled;
            macGlassHub.liquidGlassEnabled = next;
            if (macGlassHub.bar) macGlassHub.bar.liquidGlassEnabled = next;
            Settings.set("dockLiquidGlass", next);
        }
        function on() {
            macGlassHub.liquidGlassEnabled = true;
            if (macGlassHub.bar) macGlassHub.bar.liquidGlassEnabled = true;
            Settings.set("dockLiquidGlass", true);
        }
        function off() {
            macGlassHub.liquidGlassEnabled = false;
            if (macGlassHub.bar) macGlassHub.bar.liquidGlassEnabled = false;
            Settings.set("dockLiquidGlass", false);
        }
    }
}
