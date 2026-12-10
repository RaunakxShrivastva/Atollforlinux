pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

// Native Dock Service for Atoll.
// Manages desktop applications database, running toplevels from Wayland compositor,
// active window tracking, app launching, window focusing, and pin management.
Singleton {
    id: root

    // Map of normalized app ID -> { id, name, icon, exec }
    property var appDb: ({
        "zen": { id: "zen", name: "Zen Browser", icon: "zen-browser", exec: "zen" },
        "chromium": { id: "chromium", name: "Chromium", icon: "chromium", exec: "chromium" },
        "kitty": { id: "kitty", name: "kitty", icon: "kitty", exec: "kitty" },
        "dolphin": { id: "org.kde.dolphin", name: "Dolphin", icon: "org.kde.dolphin", exec: "dolphin" },
        "org.kde.dolphin": { id: "org.kde.dolphin", name: "Dolphin", icon: "org.kde.dolphin", exec: "dolphin" },
        "antigravity": { id: "antigravity", name: "Antigravity", icon: "antigravity", exec: "antigravity" }
    })
    property bool dbLoaded: false

    // Cache of desktop entries loaded from bundled JSON
    FileView {
        id: appDbFile
        path: Quickshell.shellPath("assets/desktop_entries.json")
        onLoaded: {
            try {
                root.appDb = JSON.parse(appDbFile.text());
                root.dbLoaded = true;
                root.refreshDockItems();
            } catch (e) {
                console.warn("[Atoll DockService] Failed parsing desktop_entries.json:", e);
            }
        }
    }

    // Refresh trigger whenever toplevels change
    property int toplevelRev: 0

    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            root.toplevelRev++;
            root.refreshDockItems();
        }
    }

    Connections {
        target: ToplevelManager.toplevels
        function onValuesChanged() {
            root.toplevelRev++;
            root.refreshDockItems();
        }
    }

    Connections {
        target: Settings
        function onChanged(key) {
            if (key === "dockPinnedApps" || key === "dockShowOnlyRunning" || key === "dockEnabled") {
                root.refreshDockItems();
            }
        }
    }

    // Normalize app IDs for robust matching (e.g., "org.kde.dolphin" -> "dolphin", "kitty" -> "kitty")
    function normalize(id) {
        if (!id) return "";
        var s = String(id).toLowerCase().trim();
        s = s.replace(/\.desktop$/i, "");
        return s;
    }

    // Lookup desktop app metadata
    function lookupApp(id) {
        var norm = root.normalize(id);
        if (root.appDb[norm]) return root.appDb[norm];

        // Search keys for partial match
        for (var k in root.appDb) {
            if (k === norm || k.indexOf(norm) !== -1 || norm.indexOf(k) !== -1) {
                return root.appDb[k];
            }
        }

        // Fallback
        return {
            id: id,
            name: id.charAt(0).toUpperCase() + id.slice(1),
            icon: id,
            exec: id
        };
    }

    // Resolve system icon path
    function resolveIcon(iconNameOrAppId) {
        if (!iconNameOrAppId) return "";
        var raw = String(iconNameOrAppId).trim();
        if (raw.startsWith("/") || raw.startsWith("file://")) return raw.startsWith("file://") ? raw : ("file://" + raw);

        // Try lookup in app DB first
        var info = lookupApp(raw);
        var iconTarget = (info && info.icon) ? info.icon : raw;

        // Use Quickshell built-in icon path resolver
        var resolved = Quickshell.iconPath(iconTarget, "");
        if (!resolved && iconTarget !== raw) {
            resolved = Quickshell.iconPath(raw, "");
        }
        if (!resolved) {
            resolved = Quickshell.iconPath("application-x-executable", "");
        }
        return resolved;
    }

    // Active dock items list
    property var dockItems: []

    function refreshDockItems() {
        var toplevels = [];
        try {
            toplevels = ToplevelManager.toplevels.values || [];
        } catch (e) {
            toplevels = [];
        }

        var activeTl = null;
        try {
            activeTl = ToplevelManager.activeToplevel;
        } catch (e) {
            activeTl = null;
        }

        // Group toplevels by normalized appId
        var runningMap = {};
        for (var i = 0; i < toplevels.length; i++) {
            var tl = toplevels[i];
            if (!tl || !tl.appId) continue;
            var normId = root.normalize(tl.appId);
            if (!runningMap[normId]) {
                runningMap[normId] = [];
            }
            runningMap[normId].push(tl);
        }

        var pinnedList = Settings.dockPinnedApps || [];
        var items = [];
        var handledRunning = {};

        // 1. Pinned apps
        if (!Settings.dockShowOnlyRunning) {
            for (var p = 0; p < pinnedList.length; p++) {
                var pId = pinnedList[p];
                var pNorm = root.normalize(pId);
                var meta = root.lookupApp(pId);
                var tls = runningMap[pNorm] || [];
                var isRunning = tls.length > 0;
                var isFocused = false;

                if (isRunning && activeTl) {
                    for (var t = 0; t < tls.length; t++) {
                        if (tls[t] === activeTl) {
                            isFocused = true;
                            break;
                        }
                    }
                }

                items.push({
                    appId: pId,
                    normId: pNorm,
                    name: meta.name || pId,
                    icon: root.resolveIcon(meta.icon || pId),
                    isPinned: true,
                    isRunning: isRunning,
                    isFocused: isFocused,
                    windowCount: tls.length,
                    toplevels: tls,
                    isSeparator: false
                });

                handledRunning[pNorm] = true;
            }
        }

        // 2. Unpinned running apps
        var unpinnedRunning = [];
        for (var rId in runningMap) {
            if (handledRunning[rId]) continue;
            var rTls = runningMap[rId];
            var rMeta = root.lookupApp(rId);
            var rFocused = false;
            if (activeTl) {
                for (var rt = 0; rt < rTls.length; rt++) {
                    if (rTls[rt] === activeTl) {
                        rFocused = true;
                        break;
                    }
                }
            }

            unpinnedRunning.push({
                appId: rId,
                normId: rId,
                name: rMeta.name || rId,
                icon: root.resolveIcon(rMeta.icon || rId),
                isPinned: false,
                isRunning: true,
                isFocused: rFocused,
                windowCount: rTls.length,
                toplevels: rTls,
                isSeparator: false
            });
        }

        // Add separator between pinned and unpinned if needed
        if (items.length > 0 && unpinnedRunning.length > 0) {
            items.push({
                appId: "__separator__",
                normId: "__separator__",
                name: "",
                icon: "",
                isPinned: false,
                isRunning: false,
                isFocused: false,
                windowCount: 0,
                toplevels: [],
                isSeparator: true
            });
        }

        // Append unpinned running items
        for (var u = 0; u < unpinnedRunning.length; u++) {
            items.push(unpinnedRunning[u]);
        }

        root.dockItems = items;
    }

    // App Launch
    function launch(appId) {
        if (!appId) return;
        var info = root.lookupApp(appId);
        // Try gtk-launch first
        Quickshell.execDetached(["gtk-launch", info.id || appId]);
    }

    // Window Activation / Focus Cycling
    function activateItem(item) {
        if (!item) return;
        if (item.isRunning && item.toplevels && item.toplevels.length > 0) {
            var tls = item.toplevels;
            if (tls.length === 1) {
                tls[0].activate();
            } else {
                // Cycle windows if already focused
                var activeIdx = -1;
                var activeTl = null;
                try { activeTl = ToplevelManager.activeToplevel; } catch(e) {}
                for (var i = 0; i < tls.length; i++) {
                    if (tls[i] === activeTl) {
                        activeIdx = i;
                        break;
                    }
                }
                var nextIdx = (activeIdx + 1) % tls.length;
                tls[nextIdx].activate();
            }
        } else {
            root.launch(item.appId);
        }
    }

    // Window Close
    function closeItem(item) {
        if (!item || !item.toplevels) return;
        for (var i = 0; i < item.toplevels.length; i++) {
            try {
                item.toplevels[i].close();
            } catch (e) {}
        }
    }

    // Pinning Management
    function isPinned(appId) {
        var norm = root.normalize(appId);
        var pinned = Settings.dockPinnedApps || [];
        for (var i = 0; i < pinned.length; i++) {
            if (root.normalize(pinned[i]) === norm) return true;
        }
        return false;
    }

    function togglePin(appId) {
        var norm = root.normalize(appId);
        var pinned = Settings.dockPinnedApps || [];
        var next = [];
        var found = false;
        for (var i = 0; i < pinned.length; i++) {
            if (root.normalize(pinned[i]) === norm) {
                found = true;
            } else {
                next.push(pinned[i]);
            }
        }
        if (!found) {
            next.push(appId);
        }
        Settings.set("dockPinnedApps", next);
        root.refreshDockItems();
    }

    Component.onCompleted: {
        root.refreshDockItems();
    }
}
