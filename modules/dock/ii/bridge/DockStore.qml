pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Quickshell
import shell.services as ShellCfg
import "../../../../services" as Atoll

/**
 * The shared dock store's view for the ii design.
 *
 * The ii dock keeps its knobs in shell.json's `dock` object like every other
 * design so the daemon remains the sole writer.
 */
Singleton {
    id: root

    // The shell edge the dock resolves "auto" against: the shared store's
    // edge, which the Hub and `ryoku-shell dock edge` own.
    function sharedEdge(): string {
        return ShellCfg.Dock.resolvedEdge();
    }

    // The bar geometry the window-sizing maths reads when a bar conflicts
    // with the dock's axis. Ryoku's frame bar is always horizontal at the
    // top or bottom, never vertical.
    function sharedVertical(): bool {
        return false;
    }

    function sharedBarWidth(): real {
        return ShellCfg.Config.frameThickness;
    }

    function sharedBarHeight(): real {
        return ShellCfg.Config.frameThickness;
    }

    // The shared pins in canonical form, so the design's default order can
    // be built from what the user actually pinned elsewhere.
    function sharedPinned(): var {
        return Array.from(ShellCfg.Dock.pinnedOrStarter() ?? []);
    }

    // Leaves the ii design shares with every other design: the shared store
    // owns them, so the Stage Editor's shared rows drive this dock too.
    readonly property var sharedKeys: ({
        "enable": "enabled",
        "position": "edge",
        "height": "size",
        "enableMagnification": "magnify",
        "edgeGap": "edgeGap"
    })
    // Shared keys whose meaning is the opposite of the ii leaf: a dock that
    // hides automatically is one that does not start pinned.
    readonly property var invertedSharedKeys: ({
        "pinnedOnStartup": "autohide"
    })
    // What the shared rows show while a key is unset, so this dock agrees.
    readonly property var sharedFallbacks: ({
        "magnify": true,
        "autohide": false,
        "edgeGap": 0
    })

    function frame(): var {
        const d = ShellCfg.Dock.cfg("ii", {});
        return (d && typeof d === "object") ? d : {};
    }

    // Read one option leaf: the shared keys resolve against the top-level
    // dock object (mirroring what every other design and the Hub see); the
    // pinned list prefers an explicit ii list, then the shared pins; the
    // order falls back to a list built from the shared pins; everything else
    // lives in the dock.ii frame, dotted.
    // Leaf bindings re-evaluate whenever the dock subtree is rewritten; a
    // fresh array identity on each read would look like a user change and
    // churn the store forever. Reads are memoised against a snapshot of the
    // subtree, so a binding only sees a new object when the data moved.
    // One plain object, mutated in place: never reassigned, so it stays
    // invisible to the binding engine and cannot retrigger the read.
    property var _memo: ({ state: "", data: {}, defaults: {} })

    function getAtollUtilityWidgets(): var {
        var list = [];
        if (typeof Atoll === "undefined" || !Atoll.Settings) return list;
        var custom = Atoll.Settings.values.dockUtilityWidgets;
        if (Array.isArray(custom) && custom.length > 0) {
            return custom;
        }
        if (Atoll.Settings.dockEnableClock !== false) list.push({ kind: "clock", wide: true });
        if (Atoll.Settings.dockEnableCalendar !== false) list.push({ kind: "calendar", wide: false });
        if (Atoll.Settings.dockEnableBattery !== false) list.push({ kind: "battery", wide: true });
        if (Atoll.Settings.dockEnablePomodoro) list.push({ kind: "pomodoro", wide: false });
        if (Atoll.Settings.dockEnableAiUsage) list.push({ kind: "aiUsage", wide: false });
        if (Atoll.Settings.dockEnableDisk) list.push({ kind: "disk", wide: false });
        if (Atoll.Settings.dockEnableTimer) list.push({ kind: "timer", wide: false });
        if (Atoll.Settings.dockEnableStopwatch) list.push({ kind: "stopwatch", wide: false });
        if (Atoll.Settings.dockEnableShelf) list.push({ kind: "shelf", wide: false });
        if (Atoll.Settings.dockEnableScreenshots) list.push({ kind: "screenshots", wide: false });
        if (Atoll.Settings.dockEnableFiles) list.push({ kind: "files", wide: false });
        if (Atoll.Settings.dockEnableTools) list.push({ kind: "tools", wide: false });
        if (Atoll.Settings.dockEnableWater) list.push({ kind: "water", wide: false });
        if (Atoll.Settings.dockEnableLiveDraw) list.push({ kind: "liveDraw", wide: false });
        if (Atoll.Settings.dockEnableConverter) list.push({ kind: "converter", wide: false });
        if (Atoll.Settings.dockEnableColorPicker) list.push({ kind: "colorPicker", wide: false });
        if (Atoll.Settings.dockEnableClipboard) list.push({ kind: "clipboard", wide: false });
        if (Atoll.Settings.dockEnableNotes !== false) list.push({ kind: "notes", wide: false });
        if (Atoll.Settings.dockEnableGithub !== false) list.push({ kind: "github", wide: true });
        return list;
    }

    function buildDefaultAtollDockOrder(): var {
        var orderList = [];
        if (typeof Atoll === "undefined" || !Atoll.Settings) return orderList;
        if (Atoll.Settings.dockShowPinButton !== false) orderList.push("pin");
        var pins = Atoll.Settings.dockPinnedApps || ["zen", "chromium", "kitty", "org.kde.dolphin", "antigravity"];
        for (var pi = 0; pi < pins.length; pi++) orderList.push("app:" + pins[pi]);
        orderList.push("runningApps");
        if (Atoll.Settings.dockEnableMedia !== false) orderList.push("media");
        if (Atoll.Settings.dockEnableWeather === true) orderList.push("weather");
        if (Atoll.Settings.dockEnableSports === true) orderList.push("sports");
        if (Atoll.Settings.dockEnablePreviews !== false) orderList.push("livePreview");
        if (Atoll.Settings.dockEnablePhone === true) orderList.push("phone");
        if (Atoll.Settings.dockEnableTasks !== false) orderList.push("tasks");
        
        var ulist = root.getAtollUtilityWidgets();
        for (var u = 0; u < ulist.length; u++) {
            orderList.push("util:" + ulist[u].kind);
        }

        if (Atoll.Settings.dockShowTrash !== false) orderList.push("trash");
        if (Atoll.Settings.dockShowOverviewButton !== false) orderList.push("overview");
        return orderList;
    }

    function getAtollDockOrder(): var {
        if (typeof Atoll === "undefined" || !Atoll.Settings) return [];
        var saved = Atoll.Settings.dockOrder;
        var defaultOrder = root.buildDefaultAtollDockOrder();

        if (!Array.isArray(saved) || saved.length === 0) {
            return defaultOrder;
        }

        var validItems = {};
        for (var d = 0; d < defaultOrder.length; d++) {
            validItems[defaultOrder[d]] = true;
        }

        var result = [];
        var seen = {};

        // 1. Keep valid items in user's saved order
        for (var s = 0; s < saved.length; s++) {
            var item = String(saved[s]);
            if ((validItems[item] || item.startsWith("runningApp:")) && !seen[item]) {
                result.push(item);
                seen[item] = true;
            }
        }

        // 2. Append any newly enabled items that weren't in saved order yet
        for (var d2 = 0; d2 < defaultOrder.length; d2++) {
            var defItem = defaultOrder[d2];
            if (!seen[defItem]) {
                result.push(defItem);
                seen[defItem] = true;
            }
        }

        return result;
    }

    function snapshot(): string {
        var atollState = "";
        if (typeof Atoll !== "undefined" && Atoll.Settings) {
            atollState = ":" + Atoll.Settings.dockStyle + ":" + Atoll.Settings.dockEnabled + ":" + Atoll.Settings.dockSize + ":" + Atoll.Settings.dockPlatterStyle + ":" + Atoll.Settings.dockGlassOpacity + ":" + Atoll.Settings.dockShowSpecularBorder + ":" + Atoll.Settings.dockShowDropShadow + ":" + Atoll.Settings.dockIconTheme + ":" + Atoll.Settings.dockColorTheme + ":" + Atoll.Settings.dockHideMode + ":" + Atoll.Settings.dockAutohide + ":" + Atoll.Settings.dockAlwaysHide + ":" + Atoll.Settings.dockDodgeWindows + ":" + Atoll.Settings.dockShapeMask + ":" + Atoll.Settings.dockEnableShapeMask + ":" + Atoll.Settings.dockDimInactiveIcons + ":" + Atoll.Settings.dockMonochromeIcons + ":" + Atoll.Settings.dockIslandSpacing + ":" + Atoll.Settings.dockIconSpacing + ":" + Atoll.Settings.dockShowDividers + ":" + Atoll.Settings.dockShowPinButton + ":" + Atoll.Settings.dockShowOverviewButton + ":" + Atoll.Settings.dockShowNotificationBadges + ":" + Atoll.Settings.dockMagnificationCurve + ":" + Atoll.Settings.dockCornerRadius + ":" + Atoll.Settings.dockEdgeGap + ":" + Atoll.Settings.dockEnableWeather + ":" + Atoll.Settings.dockEnableSports + ":" + Atoll.Settings.dockEnableMedia + ":" + Atoll.Settings.dockEnableTasks + ":" + Atoll.Settings.dockEnablePreviews + ":" + Atoll.Settings.dockEnablePhone + ":" + Atoll.Settings.dockShowTrash + ":" + Atoll.Settings.dockShowAddButton + ":" + Atoll.Settings.dockEnablePomodoro + ":" + Atoll.Settings.dockEnableAiUsage + ":" + Atoll.Settings.dockEnableDisk + ":" + Atoll.Settings.dockEnableTimer + ":" + Atoll.Settings.dockEnableStopwatch + ":" + Atoll.Settings.dockEnableShelf + ":" + Atoll.Settings.dockEnableScreenshots + ":" + Atoll.Settings.dockEnableFiles + ":" + Atoll.Settings.dockEnableTools + ":" + Atoll.Settings.dockEnableWater + ":" + Atoll.Settings.dockEnableLiveDraw + ":" + Atoll.Settings.dockEnableConverter + ":" + Atoll.Settings.dockEnableColorPicker + ":" + Atoll.Settings.dockEnableClipboard + ":" + Atoll.Settings.dockEnableNotes + ":" + Atoll.Settings.dockEnableGithub + ":" + JSON.stringify(Atoll.Settings.stickyNotes || []) + ":" + JSON.stringify(Atoll.Settings.dockUtilityWidgets || []) + ":" + (Atoll.Settings.dockPinnedApps || []).join(",") + ":" + JSON.stringify(Atoll.Settings.dockOrder || []);
        }
        return ShellCfg.Dock.iconRev + ":" + JSON.stringify(ShellCfg.Config.dock ?? {}) + atollState;
    }

    function pull(path: string, fallback: var): var {
        const m = root._memo;
        const snap = root.snapshot();
        if (snap !== m.state) {
            m.state = snap;
            m.data = {};
        }
        if (path in m.data)
            return m.data[path];
        const v = root.resolve(path, fallback);
        m.data[path] = v;
        return v;
    }

    // The dock's own code assigns leaves (a remove from its menu, a dragged
    // order), and an assignment drops the leaf's binding to the store. A leaf
    // whose change commit() actually wrote hands this back to itself, so a
    // later write from the Stage Editor, the Hub or the CLI still reaches the
    // dock. A change the binding itself produced writes nothing and is not
    // rebound: list leaves come back as fresh copies, and rebinding those
    // would fire the leaf again forever.
    function rebind(path: string, fallback: var): var {
        return Qt.binding(() => root.pull(path, fallback));
    }

    function resolve(path: string, fallback: var): var {
        if (typeof Atoll !== "undefined" && Atoll.Settings) {
            let res = undefined;
            if (path === "enable") res = Atoll.Settings.dockEnabled;
            else if (path === "pinnedOnStartup") {
                const mode = (typeof Atoll !== "undefined") ? Atoll.Settings.dockHideMode : "none";
                res = (mode === "none" || (!mode && !Atoll.Settings.dockAutohide && !Atoll.Settings.dockAlwaysHide && !Atoll.Settings.dockDodgeWindows));
            }
            else if (path === "height") res = Atoll.Settings.dockSize;
            else if (path === "position") res = Atoll.Settings.dockPosition;
            else if (path === "islandsStyle") res = (Atoll.Settings.dockPlatterStyle === "island" || (Atoll.Settings.dockPlatterStyle === undefined && Atoll.Settings.dockIslands));
            else if (path === "dockStyle") res = (Atoll.Settings.dockPlatterStyle === "island" || (Atoll.Settings.dockPlatterStyle === undefined && Atoll.Settings.dockIslands)) ? "islands" : "floating";
            else if (path === "shapeMask") res = Atoll.Settings.dockShapeMask;
            else if (path === "enableShapeMask") res = Atoll.Settings.dockEnableShapeMask;
            else if (path === "dimInactiveIcons") res = Atoll.Settings.dockDimInactiveIcons;
            else if (path === "monochromeIcons") res = Atoll.Settings.dockMonochromeIcons;
            else if (path === "islandSpacing") res = Atoll.Settings.dockIslandSpacing;
            else if (path === "iconSpacing") res = Atoll.Settings.dockIconSpacing;
            else if (path === "showDividers") res = Atoll.Settings.dockShowDividers;
            else if (path === "showPinButton") res = Atoll.Settings.dockShowPinButton;
            else if (path === "showOverviewButton") res = Atoll.Settings.dockShowOverviewButton;
            else if (path === "showNotificationBadges") res = Atoll.Settings.dockShowNotificationBadges;
            else if (path === "enableMagnification") res = Atoll.Settings.dockMagnify;
            else if (path === "magnificationScale") res = Atoll.Settings.dockHoverScale;
            else if (path === "magnificationCurve") res = Atoll.Settings.dockMagnificationCurve;
            else if (path === "magnificationDynamicSpacing") res = Atoll.Settings.dockCascadeScale;
            else if (path === "dockRadius" || path === "widgetRadius") res = Atoll.Settings.dockCornerRadius;
            else if (path === "edgeGap") res = Atoll.Settings.dockEdgeGap;
            else if (path === "hoverToReveal") res = Atoll.Settings.dockAutohide || Atoll.Settings.dockAlwaysHide || Atoll.Settings.dockDodgeWindows || (Atoll.Settings.dockHideMode !== "none");
            else if (path === "hoverRegionHeight") res = 8;
            else if (path === "blockHoverInFullscreen") res = Atoll.Settings.dockSmartAutohide;
            else if (path === "enableWeatherWidget") res = Atoll.Settings.dockEnableWeather;
            else if (path === "enableSportsWidget") res = Atoll.Settings.dockEnableSports;
            else if (path === "enableMediaWidget") res = Atoll.Settings.dockEnableMedia;
            else if (path === "enableTasksWidget") res = Atoll.Settings.dockEnableTasks;
            else if (path === "enableLivePreviewWidget") res = Atoll.Settings.dockEnablePreviews;
            else if (path === "showTrashButton") res = Atoll.Settings.dockShowTrash;
            else if (path === "showPhoneButton") res = Atoll.Settings.dockEnablePhone;
            else if (path === "pinnedApps") res = Atoll.Settings.dockPinnedApps || ["zen", "chromium", "kitty", "org.kde.dolphin", "antigravity"];
            else if (path === "showAddButton") res = (Atoll.Settings.dockShowAddButton !== false);
            else if (path === "utilityWidgets") res = root.getAtollUtilityWidgets();
            else if (path === "order") res = root.getAtollDockOrder();
            if (res !== undefined && res !== null) return res;
        }
        const shared = root.sharedKeys[path];
        if (shared !== undefined) {
            const v = ShellCfg.Dock.cfg(shared, root.sharedFallbacks[shared] ?? null);
            return (v === null || v === undefined) ? fallback : v;
        }
        const inverted = root.invertedSharedKeys[path];
        if (inverted !== undefined) {
            const v = ShellCfg.Dock.cfg(inverted, root.sharedFallbacks[inverted] ?? null);
            return (v === null || v === undefined) ? fallback : !v;
        }
        if (path === "pinnedApps")
            return Array.from(ShellCfg.Dock.pinnedOrStarter() ?? []);
        if (path === "order") {
            const own = root.frame().order;
            if (own !== undefined && own !== null)
                return Array.from(own, entry => {
                    const key = String(entry);
                    const prefix = key.startsWith("app:") ? "app:"
                        : key.startsWith("runningApp:") ? "runningApp:" : "";
                    return prefix ? prefix + ShellCfg.Dock.canonicalId(key.substring(prefix.length)) : key;
                });
            const built = ["pin"];
            const pins = root.sharedPinned();
            for (let i = 0; i < pins.length; i++)
                built.push("app:" + pins[i]);
            return built.concat(["runningApps", "media", "weather", "sports",
                "livePreview", "phone", "trash", "overview"]);
        }
        const parts = path.split(".");
        let node = root.frame();
        for (let i = 0; i < parts.length; i++) {
            if (node === undefined || node === null || typeof node !== "object")
                return fallback;
            node = node[parts[i]];
        }
        return (node === undefined || node === null) ? fallback : node;
    }

    // The first Changed a leaf fires is the binding's own default landing,
    // not a user edit; remembering it keeps defaults out of shell.json.
    function isDefaultWrite(path: string, current: var, value: var): bool {
        if (current !== undefined)
            return JSON.stringify(current) === JSON.stringify(value);
        const encoded = JSON.stringify(value);
        const d = root._memo.defaults;
        if (d[path] === undefined) {
            d[path] = encoded;
            return true;
        }
        return d[path] === encoded;
    }

    // Write one option leaf back, answering whether anything was written.
    // Shared keys go straight to the shared store; a pinned-apps write mirrors
    // there too so the other designs stay in sync. Everything else merges into
    // the dock.ii frame.
    function commit(path: string, value: var): bool {
        // Compare against the stored data, not the memo: an absent key reads
        // back the sentinel, and the first Changed a leaf fires is the
        // binding's own default landing, which must never be persisted.
        const current = root.resolve(path, root);
        if (current !== root && JSON.stringify(current) === JSON.stringify(value))
            return false;
        if (current === root && root.isDefaultWrite(path, undefined, value))
            return false;
        const shared = root.sharedKeys[path];
        if (shared !== undefined) {
            ShellCfg.Dock.setCfg(shared, value);
            return true;
        }
        const inverted = root.invertedSharedKeys[path];
        if (inverted !== undefined) {
            ShellCfg.Dock.setCfg(inverted, !value);
            return true;
        }
        if (typeof Atoll !== "undefined" && Atoll.Settings) {
            if (path === "pinnedApps") {
                Atoll.Settings.set("dockPinnedApps", Array.from(value ?? []));
            } else if (path === "utilityWidgets") {
                Atoll.Settings.set("dockUtilityWidgets", Array.from(value ?? []));
                var kinds = (value ?? []).map(function(e) { return typeof e === "string" ? e : e.kind; });
                Atoll.Settings.set("dockEnablePomodoro", kinds.includes("pomodoro"));
                Atoll.Settings.set("dockEnableAiUsage", kinds.includes("aiUsage"));
                Atoll.Settings.set("dockEnableDisk", kinds.includes("disk"));
                Atoll.Settings.set("dockEnableTimer", kinds.includes("timer"));
                Atoll.Settings.set("dockEnableStopwatch", kinds.includes("stopwatch"));
                Atoll.Settings.set("dockEnableShelf", kinds.includes("shelf"));
                Atoll.Settings.set("dockEnableScreenshots", kinds.includes("screenshots"));
                Atoll.Settings.set("dockEnableFiles", kinds.includes("files"));
                Atoll.Settings.set("dockEnableTools", kinds.includes("tools"));
                Atoll.Settings.set("dockEnableWater", kinds.includes("water"));
                Atoll.Settings.set("dockEnableLiveDraw", kinds.includes("liveDraw"));
                Atoll.Settings.set("dockEnableConverter", kinds.includes("converter"));
                Atoll.Settings.set("dockEnableColorPicker", kinds.includes("colorPicker"));
                Atoll.Settings.set("dockEnableClipboard", kinds.includes("clipboard"));
                Atoll.Settings.set("dockEnableClock", kinds.includes("clock"));
                Atoll.Settings.set("dockEnableCalendar", kinds.includes("calendar"));
                Atoll.Settings.set("dockEnableBattery", kinds.includes("battery"));
                Atoll.Settings.set("dockEnableNotes", kinds.includes("notes"));
                Atoll.Settings.set("dockEnableGithub", kinds.includes("github"));
            } else if (path === "enableWeather") {
                Atoll.Settings.set("dockEnableWeather", !!value);
            } else if (path === "enableMedia") {
                Atoll.Settings.set("dockEnableMedia", !!value);
            } else if (path === "enableTasks") {
                Atoll.Settings.set("dockEnableTasks", !!value);
            } else if (path === "enableSports") {
                Atoll.Settings.set("dockEnableSports", !!value);
            } else if (path === "enableLivePreviewWidget") {
                Atoll.Settings.set("dockEnablePreviews", !!value);
            } else if (path === "showPhoneButton") {
                Atoll.Settings.set("dockEnablePhone", !!value);
            } else if (path === "showTrashButton") {
                Atoll.Settings.set("dockShowTrash", !!value);
            } else if (path === "showOverviewButton") {
                Atoll.Settings.set("dockShowOverviewButton", !!value);
            } else if (path === "showPinButton") {
                Atoll.Settings.set("dockShowPinButton", !!value);
            } else if (path === "showAddButton") {
                Atoll.Settings.set("dockShowAddButton", !!value);
            } else if (path === "order") {
                var orderArr = Array.from(value ?? []);
                Atoll.Settings.set("dockOrder", orderArr);

                // Sync pinned apps order if apps were moved
                var newPins = [];
                var currentPins = Atoll.Settings.dockPinnedApps || [];
                for (var oi = 0; oi < orderArr.length; oi++) {
                    var itemKey = String(orderArr[oi]);
                    if (itemKey.startsWith("app:")) {
                        var appId = itemKey.substring(4);
                        if (currentPins.indexOf(appId) >= 0 && newPins.indexOf(appId) < 0) {
                            newPins.push(appId);
                        }
                    }
                }
                for (var cpi = 0; cpi < currentPins.length; cpi++) {
                    if (newPins.indexOf(currentPins[cpi]) < 0) {
                        newPins.push(currentPins[cpi]);
                    }
                }
                if (newPins.length > 0 && JSON.stringify(newPins) !== JSON.stringify(currentPins)) {
                    Atoll.Settings.set("dockPinnedApps", newPins);
                    try { ShellCfg.Dock.setPinned(newPins); } catch(e) {}
                }

                // Sync utility widgets order if utilities were moved
                var newUtils = [];
                var currentUtils = root.getAtollUtilityWidgets();
                for (var oui = 0; oui < orderArr.length; oui++) {
                    var utilKey = String(orderArr[oui]);
                    if (utilKey.startsWith("util:")) {
                        var uKind = utilKey.substring(5);
                        var found = currentUtils.find(function(u) { return (typeof u === "string" ? u : u.kind) === uKind; });
                        if (found && !newUtils.some(function(u) { return (typeof u === "string" ? u : u.kind) === uKind; })) {
                            newUtils.push(found);
                        }
                    }
                }
                for (var cui = 0; cui < currentUtils.length; cui++) {
                    var uKind2 = typeof currentUtils[cui] === "string" ? currentUtils[cui] : currentUtils[cui].kind;
                    if (!newUtils.some(function(u) { return (typeof u === "string" ? u : u.kind) === uKind2; })) {
                        newUtils.push(currentUtils[cui]);
                    }
                }
                if (newUtils.length > 0 && JSON.stringify(newUtils) !== JSON.stringify(currentUtils)) {
                    Atoll.Settings.set("dockUtilityWidgets", newUtils);
                }
            }
        }
        if (path === "pinnedApps") {
            try { ShellCfg.Dock.setPinned(Array.from(value ?? [])); } catch(e) {}
            return true;
        }
        const next = JSON.parse(JSON.stringify(root.frame()));
        const parts = path.split(".");
        let node = next;
        for (let i = 0; i < parts.length - 1; i++) {
            if (node[parts[i]] === undefined || typeof node[parts[i]] !== "object")
                node[parts[i]] = {};
            node = node[parts[i]];
        }
        node[parts[parts.length - 1]] = value;
        ShellCfg.Dock.setCfg("ii", next);
        return true;
    }
}
