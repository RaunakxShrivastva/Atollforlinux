import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../services" as Atoll
import "CaptureGate.js" as CaptureGate

// Shared Liquid Glass backdrop hub (ported from 0-ss/MacShell).
// Provides live Hyprland monitor/window geometry, wallpaper detection,
// and storm-safe ScreencopyView admission for both Atoll Dock and MacBar.
Scope {
    id: sharedHub

    FontLoader { id: uiFontLoader; source: Qt.resolvedUrl("assets/fonts/OpenRunde-Regular.otf") }
    FontLoader { id: uiBoldFontLoader; source: Qt.resolvedUrl("assets/fonts/OpenRunde-Semibold.otf") }

    property var monData: []
    property var glassClients: []
    property var wallpaperMap: ({})
    readonly property string boldFontFamily: uiBoldFontLoader.status === FontLoader.Ready ? uiBoldFontLoader.name : "Open Runde Semibold"

    property var bar: null
    property var dock: null
    property var widgets: null
    property var desktop: null
    property var about: null

    function openSettings(pane) {
        Atoll.Settings.open(pane || "general");
    }

    property bool barWantsGeo: false
    property bool dockWantsGeo: false
    property bool overviewWantsGeo: false
    property bool stageWantsGeo: false
    property bool stageManagerOn: false
    property bool liquidGlassEnabled: true
    property string stageEdge: "left"         // "left" | "right" | "top" | "bottom"
    property bool stageAutoHide: false
    property var stageClients: []
    property string stageActiveAddr: ""
    signal stageSplitRequested(string addr)
    property bool barWantsWallpaper: false
    property bool dockWantsWallpaper: false
    property bool widgetsWantWallpaper: false
    signal overviewToggleRequested()

    property bool captureQuiet: false
    readonly property bool wantQuiet: bar ? (bar.recording || bar.recRun || (bar.privacy && bar.privacy.share && bar.privacy.share.length > 0)) : false
    onWantQuietChanged: {
        if (wantQuiet) {
            quietRelease.stop();
            captureQuiet = true;
        } else {
            quietRelease.restart();
        }
    }
    Timer { id: quietRelease; interval: 1500; onTriggered: sharedHub.captureQuiet = false }

    property bool churn: false
    property bool storm: false
    Timer {
        interval: 250; repeat: true; running: sharedHub.barWantsGeo || sharedHub.dockWantsGeo || sharedHub.overviewWantsGeo || sharedHub.stageWantsGeo
        onTriggered: {
            if (CaptureGate.recentFails(2000) >= 5) {
                stormEnd.restart();
                if (!sharedHub.storm) sharedHub.storm = true;
            }
        }
    }
    Timer { id: stormEnd; interval: 1200; onTriggered: sharedHub.storm = false }

    readonly property bool barHold: preClose || (bar ? bar.gaming : false) || (churn && Quickshell.env("MACSHELL_CHURNPAUSE") === "1")
    readonly property bool glassHold: (churn && Quickshell.env("MACSHELL_CHURNPAUSE") !== "0") || storm || preClose || (bar ? bar.gaming : false)
    property var closingWins: ({})
    Timer { id: closingForget; interval: 3000; onTriggered: sharedHub.closingWins = ({}) }
    Timer { id: churnRelease; interval: 350; onTriggered: sharedHub.churn = false }

    property bool preClose: false
    property var preCloseQueue: []
    Timer {
        id: preCloseT
        interval: 150
        onTriggered: {
            var q = sharedHub.preCloseQueue;
            sharedHub.preCloseQueue = [];
            for (var i = 0; i < q.length; i++) {
                try { q[i](); } catch (err) { console.log("[macshell] close:", err); }
            }
            preCloseDone.restart();
        }
    }
    Timer { id: preCloseDone; interval: 250; onTriggered: if (sharedHub.preCloseQueue.length === 0) sharedHub.preClose = false }
    function closeQuietly(fn) {
        preClose = true;
        preCloseDone.stop();
        var q = preCloseQueue.slice();
        q.push(fn);
        preCloseQueue = q;
        preCloseT.restart();
    }

    function tlPrune() {
        var ts = Hyprland.toplevels.values, live = {}, k;
        for (var i = 0; i < ts.length; i++) live[ts[i].address] = true;
        for (k in tlState.ready) if (!live[k]) delete tlState.ready[k];
    }

    Timer { id: wpKick; interval: 250; onTriggered: sharedHub.refreshWallpaper() }
    function refreshWallpaper() { if (!wpProc.running) wpProc.running = true; }

    Process {
        id: geoProc
        command: ["sh", "-c", "printf '{\"m\":'; hyprctl -j monitors; printf ',\"c\":'; hyprctl -j clients; printf '}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text === sharedHub.geoLast) return;
                sharedHub.geoLast = text;
                sharedHub.geoHot = true; geoCool.restart();
                try {
                    var o = JSON.parse(text);
                    sharedHub.monData = o.m;
                    sharedHub.glassClients = o.c;
                } catch (err) { }
            }
        }
    }

    property bool geoHot: true
    property string lastActive: ""
    property string geoLast: ""
    Timer { id: geoCool; interval: 1500; onTriggered: sharedHub.geoHot = false }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "openwindow" || event.name === "closewindow") {
                sharedHub.churn = true;
                churnRelease.restart();
            }
            if (event.name === "closewindow") {
                var cw = {}, a = String(event.data).replace(/^0x/, "");
                for (var k in sharedHub.closingWins) cw[k] = true;
                cw[a] = true;
                sharedHub.closingWins = cw;
                closingForget.restart();
            }
            var en = event.name;
            if (en === "windowtitle" || en === "windowtitlev2" || en === "activewindow") return;
            if (en === "screencast" || en === "screencastv2") return;
            if (en === "workspace" || en === "workspacev2" || en === "focusedmon" || en === "focusedmonv2"
                || en === "activespecial" || en === "activespecialv2"
                || en === "moveworkspace" || en === "moveworkspacev2" || en === "movewindow" || en === "movewindowv2"
                || en === "fullscreen" || en === "changefloatingmode" || en === "openwindow" || en === "closewindow") {
                try { Hyprland.refreshMonitors(); Hyprland.refreshToplevels(); } catch (err) { }
                if (en.indexOf("workspace") >= 0 || en.indexOf("focusedmon") === 0) wpKick.restart();
                sharedHub.kickGeo();
            }
            if (en === "activewindowv2") {
                if (event.data === sharedHub.lastActive) return;
                sharedHub.lastActive = event.data;
            }
            sharedHub.geoHot = true; geoCool.restart(); tlDebounce.restart();
        }
    }

    property int tlTick: 0
    property var tlState: ({ ready: {}, last: 0, next: 0 })
    Timer { id: tlYoung; onTriggered: { sharedHub.tlState.next = 0; sharedHub.tlTick++; } }
    Timer { id: tlDebounce; interval: 120; onTriggered: { sharedHub.tlPrune(); sharedHub.tlSeed(); sharedHub.tlTick++; } }

    function tlArm() {
        var st = tlState, d = st.next - Date.now();
        tlYoung.interval = Math.max(10, d) + 15;
        tlYoung.restart();
    }

    function tlSeed() {
        var ts = Hyprland.toplevels.values, st = tlState, now = Date.now();
        for (var i = 0; i < ts.length; i++) {
            var a = ts[i].address;
            if (st.ready[a] === undefined) {
                st.ready[a] = Math.max(now + 100, st.last + 70);
                st.last = st.ready[a];
            }
        }
    }

    function tlFor(addr) {
        var a = String(addr).replace(/^0x/, "");
        var ts = Hyprland.toplevels.values;
        for (var i = 0; i < ts.length; i++) {
            if (ts[i].address !== a) continue;
            var st = tlState, now = Date.now();
            if (st.ready[a] === undefined) {
                st.ready[a] = Math.max(now + 100, st.last + 70);
                st.last = st.ready[a];
            }
            if (st.ready[a] > now) {
                if (st.next === 0 || st.ready[a] < st.next) {
                    st.next = st.ready[a];
                    Qt.callLater(tlArm);
                }
                return null;
            }
            return ts[i].wayland;
        }
        return null;
    }

    Timer {
        interval: sharedHub.geoHot ? 90 : 250
        repeat: true
        running: (sharedHub.barWantsGeo || sharedHub.dockWantsGeo || sharedHub.overviewWantsGeo || sharedHub.stageWantsGeo) && !sharedHub.ipcOk
        triggeredOnStart: true
        onTriggered: if (!geoProc.running) geoProc.running = true
    }

    property bool ipcOk: false
    property bool ipcBroken: false
    property int monTick: 0
    function ipcPoll() {
        var ts, ms, i, o, m, cl = [], mo = [];
        try {
            ts = Hyprland.toplevels.values;
            ms = Hyprland.monitors.values;
            for (i = 0; i < ts.length; i++) { o = ts[i].lastIpcObject; if (o && o.address !== undefined) cl.push(o); }
            for (i = 0; i < ms.length; i++) { m = ms[i].lastIpcObject; if (m && m.name !== undefined) mo.push(m); }
            Hyprland.refreshToplevels();
            Hyprland.refreshMonitors();
        } catch (err) {
            ipcBroken = true; ipcOk = false; return;
        }
        if (mo.length === 0 || (ts.length > 0 && cl.length === 0)) { ipcOk = false; return; }
        ipcOk = true;
        tlSeed();
        var key = "", j, c, at, sz;
        for (j = 0; j < mo.length; j++) {
            m = mo[j];
            key += m.name + "," + m.x + "," + m.y + "," + m.width + "," + m.height + "," + m.scale + ","
                 + (m.activeWorkspace ? m.activeWorkspace.id : 0) + "," + (m.specialWorkspace ? m.specialWorkspace.id : 0) + ";";
        }
        key += "|";
        for (j = 0; j < cl.length; j++) {
            c = cl[j]; at = c.at; sz = c.size;
            key += c.address + "," + (at ? at[0] + "," + at[1] : "") + "," + (sz ? sz[0] + "," + sz[1] : "") + ","
                 + (c.workspace ? c.workspace.id : 0) + "," + c.monitor + "," + (c.floating ? 1 : 0) + "," + c.fullscreen + ","
                 + (c.mapped ? 1 : 0) + (c.hidden ? 1 : 0) + ";";
        }
        if (key === geoLast) return;
        geoLast = key;
        geoHot = true; geoCool.restart();
        monData = mo;
        glassClients = cl;
    }

    function kickGeo() {
        geoLast = ""; geoHot = true; geoCool.restart(); tlDebounce.restart();
        kickPass = 0; kickT.restart();
        if (!geoProc.running) geoProc.running = true;
    }
    property int kickPass: 0
    Timer {
        id: kickT; interval: 120; repeat: true
        onTriggered: {
            sharedHub.kickPass++;
            if (sharedHub.ipcOk && !sharedHub.ipcBroken) sharedHub.ipcPoll();
            else {
                try { Hyprland.refreshMonitors(); Hyprland.refreshToplevels(); } catch (err) { }
                if (!geoProc.running) geoProc.running = true;
            }
            if (sharedHub.kickPass >= 6) kickT.stop();
        }
    }
    Timer {
        interval: sharedHub.geoHot ? 33 : 2500
        repeat: true
        running: (sharedHub.barWantsGeo || sharedHub.dockWantsGeo || sharedHub.overviewWantsGeo || sharedHub.stageWantsGeo) && !sharedHub.ipcBroken
        triggeredOnStart: true
        onTriggered: sharedHub.ipcPoll()
    }

    Process {
        id: wpProc
        command: ["sh", "-c",
            "out=\"\"\n"
            + "st=\"${XDG_STATE_HOME:-$HOME/.local/state}/noctalia\"; ns=\"${NOCTALIA_STATE_HOME:-/nonexistent}\"\n"
            + "for f in \"$ns/settings.toml\" \"$st/settings.toml\" \"$HOME/.config/noctalia/settings.toml\" \"$HOME/.config/noctalia/config.toml\"; do\n"
            + "  [ -f \"$f\" ] || continue\n"
            + "  out=\"$out$(awk '\n"
            + "    /^[ \\t]*\\[\\[/ { sec = \"\"; next }\n"
            + "    /^[ \\t]*\\[/ { sec = $0; gsub(/[\\[\\] \\t\"]/, \"\", sec); next }\n"
            + "    sec ~ /^wallpaper\\.(default|last|monitors\\..+)$/ && /^[ \\t]*path[ \\t]*=/ {\n"
            + "      v = $0; sub(/^[^=]*=[ \\t]*\"/, \"\", v); sub(/\".*$/, \"\", v); print sec \"\\t\" v\n"
            + "    }' \"$f\")\n"
            + "\"\n"
            + "done\n"
            + "if [ -z \"$(printf %s \"$out\" | tr -d ' \\t\\n')\" ]; then\n"
            + "  p=$(swww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1)\n"
            + "  [ -f \"$p\" ] || p=\"\"\n"
            + "  [ -z \"$p\" ] && p=$(awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1)\n"
            + "  [ -f \"$p\" ] || p=\"\"\n"
            + "  [ -z \"$p\" ] && p=$(hyprctl hyprpaper listactive 2>/dev/null | head -n1 | sed 's/.*= //')\n"
            + "  [ -f \"$p\" ] || p=\"\"\n"
            + "  if [ -z \"$p\" ]; then f=\"$HOME/.config/hypr/hyprpaper.conf\"\n"
            + "    [ -f \"$f\" ] && p=$(grep -E '^[[:space:]]*(path|wallpaper)[[:space:]]*=' \"$f\" | head -n1 | sed -E 's/^[^=]*=[[:space:]]*//; s/^[^,\\/]*,//')\n"
            + "    [ -f \"$p\" ] || p=\"\"\n"
            + "  fi\n"
            + "  if [ -z \"$p\" ]; then f=\"${XDG_STATE_HOME:-$HOME/.local/state}/ryoku-wallpaper\"\n"
            + "    [ -f \"$f\" ] && p=$(head -n1 \"$f\" | tr -d '\\r\\n')\n"
            + "    [ -f \"$p\" ] || p=\"\"\n"
            + "  fi\n"
            + "  if [ -z \"$p\" ]; then f=\"${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/kos/wallpaper.ini\"\n"
            + "    [ -f \"$f\" ] && p=$(grep -E '^[[:space:]]*image[[:space:]]*=' \"$f\" | head -n1 | sed -E 's/^[^=]*=[[:space:]]*//')\n"
            + "  fi\n"
            + "  p=$(printf %s \"$p\" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')\n"
            + "  [ -n \"$p\" ] && out=\"wallpaper.default$(printf '\\t')$p\"\n"
            + "fi\n"
            + "printf '%s' \"$out\"\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var m = {}, lines = text.split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var k = lines[i].indexOf("\t");
                    if (k <= 0) continue;
                    var key = lines[i].substring(0, k).trim(), val = lines[i].substring(k + 1).trim();
                    if (val !== "" && m[key] === undefined) m[key] = val;
                }
                if (JSON.stringify(m) !== JSON.stringify(sharedHub.wallpaperMap)) sharedHub.wallpaperMap = m;
            }
        }
    }

    Timer {
        interval: 4000
        repeat: true
        triggeredOnStart: true
        running: sharedHub.barWantsWallpaper || sharedHub.dockWantsWallpaper || sharedHub.widgetsWantWallpaper || sharedHub.overviewWantsGeo
        onTriggered: sharedHub.refreshWallpaper()
    }
    Component.onCompleted: refreshWallpaper()
}
