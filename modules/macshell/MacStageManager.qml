import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

// macOS Stage Manager sidebar for Atoll (Hyprland + Quickshell).
// Supports Left / Right / Top / Bottom edges, 3D perspective cards, auto-hide, and Split View.
Scope {
    id: root

    property var hub: null
    property bool enabled: false
    readonly property string edge: (hub && hub.stageEdge) ? hub.stageEdge : "left"
    readonly property bool autoHide: hub ? hub.stageAutoHide : false

    // Keep MacGlassHub toplevel captures warm while Stage Manager is enabled
    Binding {
        target: root.hub
        property: "stageWantsGeo"
        value: root.enabled
        when: root.hub !== null
    }

    property var clientsData: []
    property string activeAddr: ""
    property int activeWsId: 1
    property bool activeFullscreen: false
    property string savedGapsOut: ""
    property bool gapApplied: false

    readonly property bool wantStageGap: enabled && !autoHide && stageWindows.length > 0 && !activeFullscreen
    onWantStageGapChanged: syncStageGap()
    onEdgeChanged: {
        if (gapApplied) applyEdgeGap();
    }
    Component.onDestruction: if (gapApplied) restoreStageGap()

    function syncStageGap() {
        if (wantStageGap) {
            if (!gapApplied) {
                gapGetProc.running = false;
                gapGetProc.running = true;
            } else {
                applyEdgeGap();
            }
        } else if (gapApplied) {
            restoreStageGap();
        }
    }

    function applyGaps(t, r, b, l) {
        var lua = "function() hl.config({ general = { gaps_out = { top = " + t + ", right = " + r + ", bottom = " + b + ", left = " + l + " } } }) end";
        var std = t + " " + r + " " + b + " " + l;
        Quickshell.execDetached(["sh", "-c", "hyprctl dispatch \"" + lua + "\" 2>/dev/null | grep -qx 'ok' || hyprctl keyword general:gaps_out \"" + std + "\""]);
    }

    function applyEdgeGap() {
        var base = (savedGapsOut !== "") ? savedGapsOut : "16 16 16 16";
        var p = base.split(/\s+/);
        if (p.length !== 4) p = ["16", "16", "16", "16"];
        var t = p[0], r = p[1], b = p[2], l = p[3];
        if (edge === "left") l = "184";
        else if (edge === "right") r = "184";
        else if (edge === "top") t = "146";
        else if (edge === "bottom") b = "146";
        applyGaps(t, r, b, l);
    }

    function restoreStageGap() {
        gapApplied = false;
        if (savedGapsOut !== "") {
            var p = savedGapsOut.split(/\s+/);
            if (p.length === 4) applyGaps(p[0], p[1], p[2], p[3]);
        }
    }

    Process {
        id: gapGetProc
        command: ["hyprctl", "getoption", "general:gaps_out"]
        stdout: StdioCollector {
            onStreamFinished: {
                var m = text.match(/css gap data:\s*([0-9]+\s+[0-9]+\s+[0-9]+\s+[0-9]+)/);
                var base = m ? m[1].trim() : "16 16 16 16";
                var parts = base.split(/\s+/);
                if (parts.length === 4) {
                    if (!root.gapApplied) root.savedGapsOut = base;
                    if (root.wantStageGap) {
                        root.gapApplied = true;
                        root.applyEdgeGap();
                    }
                }
            }
        }
    }

    onEnabledChanged: {
        if (enabled) refreshHypr();
    }

    function refreshHypr() {
        clProc.running = false;
        clProc.running = true;
    }

    function dispatchCmd(luaExpr, stdCmd) {
        var cmd = "hyprctl dispatch \"" + luaExpr + "\" 2>/dev/null | grep -qx 'ok' || hyprctl dispatch " + stdCmd;
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    function focusWindow(addr) {
        if (!addr) return;
        dispatchCmd("hl.dsp.focus({ window = 'address:" + addr + "' })", "focuswindow address:" + addr);
        refreshDelayT.restart();
    }

    function closeWindow(addr) {
        if (!addr) return;
        dispatchCmd("hl.dsp.window.close({ window = 'address:" + addr + "' })", "closewindow address:" + addr);
        refreshDelayT.restart();
    }

    // Split View: bring a second window onto the active workspace, unfloat both if needed, so 2 apps tile side-by-side
    function splitWithWindow(addr2) {
        if (!addr2) return;
        var ws = String(root.activeWsId > 0 ? root.activeWsId : 1);
        var c2 = null, c1 = null;
        for (var i = 0; i < clientsData.length; i++) {
            if (String(clientsData[i].address) === addr2) c2 = clientsData[i];
            if (String(clientsData[i].address) === root.activeAddr) c1 = clientsData[i];
        }
        var cmds = [];
        // Move second window to current workspace if it's on another workspace
        if (!c2 || !c2.workspace || String(c2.workspace.id) !== ws) {
            cmds.push("(hyprctl dispatch \"hl.dsp.window.move({ workspace = '" + ws + "', window = 'address:" + addr2 + "', silent = true })\" 2>/dev/null | grep -qx 'ok' || hyprctl dispatch movetoworkspacesilent " + ws + ",address:" + addr2 + ")");
        }
        // Unfloat second window if floating so Hyprland tiles it side-by-side
        if (c2 && c2.floating) {
            cmds.push("(hyprctl dispatch \"hl.dsp.focus({ window = 'address:" + addr2 + "' })\" 2>/dev/null | grep -qx 'ok' || hyprctl dispatch focuswindow address:" + addr2 + ")");
            cmds.push("(hyprctl dispatch \"hl.dsp.window.float({ action = 'tile' })\" 2>/dev/null | grep -qx 'ok' || hyprctl dispatch togglefloating address:" + addr2 + ")");
        }
        // Unfloat active window too if floating
        if (c1 && c1.floating && root.activeAddr !== "") {
            cmds.push("(hyprctl dispatch \"hl.dsp.focus({ window = 'address:" + root.activeAddr + "' })\" 2>/dev/null | grep -qx 'ok' || hyprctl dispatch focuswindow address:" + root.activeAddr + ")");
            cmds.push("(hyprctl dispatch \"hl.dsp.window.float({ action = 'tile' })\" 2>/dev/null | grep -qx 'ok' || hyprctl dispatch togglefloating address:" + root.activeAddr + ")");
        }
        cmds.push("(hyprctl dispatch \"hl.dsp.focus({ window = 'address:" + addr2 + "' })\" 2>/dev/null | grep -qx 'ok' || hyprctl dispatch focuswindow address:" + addr2 + ")");
        Quickshell.execDetached(["sh", "-c", cmds.join(" && ")]);
        refreshDelayT.restart();
    }

    Connections {
        target: root.hub
        function onStageSplitRequested(addr) { root.splitWithWindow(addr); }
        function onGlassClientsChanged() {
            if (root.enabled) root.refreshHypr();
        }
    }

    Timer {
        id: refreshDelayT
        interval: 220
        onTriggered: root.refreshHypr()
    }

    // Refresh window list periodically when enabled (or when Control Center is open for Split View picker)
    Timer {
        interval: 900
        repeat: true
        running: root.enabled || (root.hub && root.hub.barWantsGeo)
        onTriggered: root.refreshHypr()
    }

    Process {
        id: clProc
        command: ["sh", "-c", "hyprctl -j activewindow; echo '---'; hyprctl -j activeworkspace; echo '---'; hyprctl -j clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                var parts = text.split("---");
                try {
                    if (parts[0] && parts[0].trim()) {
                        var aw = JSON.parse(parts[0].trim());
                        root.activeAddr = (aw && aw.address) ? String(aw.address) : "";
                        root.activeFullscreen = !!(aw && aw.fullscreen && aw.fullscreen !== 0);
                    }
                    if (parts[1] && parts[1].trim()) {
                        var ws = JSON.parse(parts[1].trim());
                        if (ws && ws.id) root.activeWsId = ws.id;
                    }
                    if (parts[2] && parts[2].trim()) {
                        var list = JSON.parse(parts[2].trim()) || [];
                        var filtered = list.filter(function(c) {
                            return c && c.mapped && !c.hidden && c.workspace && c.workspace.id > 0
                                && c.size && c.size[0] > 20 && c.size[1] > 20;
                        });
                        filtered.sort(function(a, b) {
                            return (a.focusHistoryID || 0) - (b.focusHistoryID || 0);
                        });
                        root.clientsData = filtered;
                        if (root.hub) {
                            root.hub.stageClients = filtered;
                            root.hub.stageActiveAddr = root.activeAddr;
                        }
                    }
                } catch (e) {}
            }
        }
    }

    function iconForClass(cls) {
        if (!cls) return "";
        try {
            if (typeof DesktopEntries !== "undefined") {
                var de = DesktopEntries.heuristicLookup(cls);
                if (de && de.icon) return Quickshell.iconPath(de.icon, "application-x-executable");
            }
        } catch (e) {}
        return Quickshell.iconPath(String(cls).toLowerCase(), "application-x-executable");
    }

    // Background windows (exclude currently active window, max 6 cards)
    readonly property var stageWindows: {
        var out = [];
        for (var i = 0; i < clientsData.length; i++) {
            var c = clientsData[i];
            if (String(c.address) === root.activeAddr) continue;
            out.push(c);
            if (out.length >= 6) break;
        }
        return out;
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: smWin
            required property var modelData
            screen: modelData

            readonly property bool isHoriz: root.edge === "top" || root.edge === "bottom"

            anchors {
                top: root.edge === "left" || root.edge === "right" || root.edge === "top"
                bottom: root.edge === "left" || root.edge === "right" || root.edge === "bottom"
                left: root.edge === "left" || root.edge === "top" || root.edge === "bottom"
                right: root.edge === "right" || root.edge === "top" || root.edge === "bottom"
            }
            margins {
                top: (root.edge === "left" || root.edge === "right" || root.edge === "top") ? 32 : 0
                bottom: (root.edge === "left" || root.edge === "right" || root.edge === "bottom") ? 68 : 0
            }
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            WlrLayershell.layer: root.autoHide ? WlrLayer.Top : WlrLayer.Bottom
            WlrLayershell.namespace: "atoll-stagemanager"
            color: "transparent"

            readonly property bool hasCards: root.stageWindows.length > 0
            readonly property bool wantReveal: root.enabled && hasCards && !root.activeFullscreen && (!root.autoHide || edgeHover.hovered || stripHover.hovered)

            property real revealProg: wantReveal ? 1.0 : 0.0
            Behavior on revealProg {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }

            visible: root.enabled && hasCards
            implicitWidth: isHoriz ? modelData.width : (wantReveal || revealProg > 0.02 ? 200 : 10)
            implicitHeight: isHoriz ? (wantReveal || revealProg > 0.02 ? 136 : 10) : modelData.height

            // Edge hover trigger when auto-hide is enabled
            Item {
                anchors.top: (root.edge === "bottom") ? undefined : parent.top
                anchors.bottom: (root.edge === "top") ? undefined : parent.bottom
                anchors.left: (root.edge === "right") ? undefined : parent.left
                anchors.right: (root.edge === "left") ? undefined : parent.right
                width: smWin.isHoriz ? parent.width : 10
                height: smWin.isHoriz ? 10 : parent.height
                HoverHandler { id: edgeHover }
            }

            // Stage Manager cards strip
            Item {
                id: stripWrap
                x: root.edge === "left" ? (-180 * (1.0 - smWin.revealProg)) : (root.edge === "right" ? (parent.width - width + 180 * (1.0 - smWin.revealProg)) : 0)
                y: root.edge === "top" ? (-120 * (1.0 - smWin.revealProg)) : (root.edge === "bottom" ? (parent.height - height + 120 * (1.0 - smWin.revealProg)) : 0)
                width: smWin.isHoriz ? parent.width : 200
                height: smWin.isHoriz ? 136 : parent.height
                opacity: smWin.revealProg

                HoverHandler { id: stripHover }

                Flow {
                    id: cardsFlow
                    flow: smWin.isHoriz ? Flow.LeftToRight : Flow.TopToBottom
                    spacing: 16
                    x: smWin.isHoriz ? Math.max(16, (parent.width - width) / 2) : (root.edge === "left" ? 16 : (parent.width - width - 16))
                    y: smWin.isHoriz ? (root.edge === "top" ? 8 : (parent.height - height - 8)) : Math.max(40, (parent.height - height) / 2)

                    Repeater {
                        model: root.stageWindows
                        delegate: Item {
                            id: stageItem
                            required property var modelData
                            required property int index

                            readonly property string addr: String(modelData.address || "")
                            readonly property real rawW: Math.max(100, modelData.size ? modelData.size[0] : 800)
                            readonly property real rawH: Math.max(80, modelData.size ? modelData.size[1] : 600)
                            readonly property real aspect: Math.max(1.25, Math.min(1.65, rawW / rawH))
                            readonly property real cardW: smWin.isHoriz ? 142 : 148
                            readonly property real cardH: Math.round(cardW / aspect)
                            readonly property bool hovered: itemMa.containsMouse || closeMa.containsMouse || splitMa.containsMouse

                            width: cardW + 18
                            height: cardH + 12

                            // 3D perspective-tilted card container adapted to chosen edge
                            Item {
                                id: card3d
                                x: root.edge === "left" ? (hovered ? 8 : 0) : (root.edge === "right" ? (hovered ? 0 : 8) : 0)
                                y: root.edge === "top" ? (hovered ? 6 : 0) : (root.edge === "bottom" ? (hovered ? 0 : 6) : 0)
                                width: stageItem.cardW
                                height: stageItem.cardH
                                scale: hovered ? 1.06 : 1.0

                                Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                transform: Rotation {
                                    origin.x: root.edge === "right" ? stageItem.cardW : (smWin.isHoriz ? stageItem.cardW * 0.5 : 0)
                                    origin.y: root.edge === "bottom" ? stageItem.cardH : (smWin.isHoriz ? 0 : stageItem.cardH * 0.5)
                                    axis {
                                        x: smWin.isHoriz ? 1 : 0
                                        y: smWin.isHoriz ? 0 : 1
                                        z: 0
                                    }
                                    angle: {
                                        if (root.edge === "left") return hovered ? -6 : -32;
                                        if (root.edge === "right") return hovered ? 6 : 32;
                                        if (root.edge === "top") return hovered ? 6 : 26;
                                        return hovered ? -6 : -26;
                                    }
                                    Behavior on angle { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                }

                                // Soft macOS card drop shadow
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    anchors.topMargin: 5
                                    radius: 14
                                    color: Qt.rgba(0, 0, 0, hovered ? 0.52 : 0.36)
                                }

                                // Subtle stacked-window card peeking behind
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.leftMargin: root.edge === "right" ? -4 : 4
                                    anchors.rightMargin: root.edge === "right" ? 4 : -4
                                    anchors.topMargin: -4
                                    anchors.bottomMargin: 4
                                    radius: 12
                                    color: Qt.rgba(0.14, 0.16, 0.22, 0.55)
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.16)
                                }

                                // Rounded glass card frame
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 12
                                    color: Qt.rgba(0.10, 0.12, 0.17, 0.90)
                                    border.width: hovered ? 1.5 : 1
                                    border.color: hovered ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.28)

                                    Item {
                                        anchors.fill: parent
                                        anchors.margins: 2

                                        Image {
                                            anchors.centerIn: parent
                                            width: 34; height: 34
                                            source: root.iconForClass(modelData.class)
                                            visible: !smCap.hasContent
                                            smooth: true
                                        }

                                        ScreencopyView {
                                            id: smCap
                                            anchors.fill: parent
                                            captureSource: (root.enabled && smWin.wantReveal && root.hub) ? root.hub.tlFor(stageItem.addr) : null
                                            live: root.enabled && smWin.wantReveal
                                            visible: false
                                        }

                                        Rectangle {
                                            id: smMask
                                            anchors.fill: parent
                                            radius: 10
                                            color: "#ffffff"
                                            visible: false
                                            layer.enabled: true
                                        }

                                        MultiEffect {
                                            anchors.fill: parent
                                            source: smCap
                                            visible: smCap.hasContent
                                            maskEnabled: true
                                            maskSource: smMask
                                        }
                                    }
                                }

                                // Clean macOS app icon badge at bottom-left
                                Image {
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    anchors.leftMargin: -8
                                    anchors.bottomMargin: -8
                                    width: 32; height: 32
                                    source: root.iconForClass(modelData.class)
                                    smooth: true
                                }
                            }

                            // Click / middle-click MouseArea
                            MouseArea {
                                id: itemMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(mouse) {
                                    if (mouse.button === Qt.MiddleButton) {
                                        root.closeWindow(stageItem.addr);
                                    } else {
                                        root.focusWindow(stageItem.addr);
                                    }
                                }
                            }

                            // Split View ('◫') button next to Close on hover
                            Rectangle {
                                anchors.top: parent.top
                                anchors.right: closeBtn.left
                                anchors.rightMargin: 4
                                anchors.topMargin: -6
                                z: 10
                                width: 22; height: 22; radius: 11
                                visible: hovered
                                color: splitMa.containsMouse ? "#0A84FF" : Qt.rgba(0.14, 0.16, 0.22, 0.94)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.38)
                                Text {
                                    anchors.centerIn: parent
                                    text: "◫"
                                    color: "#FFFFFF"
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: splitMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(mouse) {
                                        mouse.accepted = true;
                                        root.splitWithWindow(stageItem.addr);
                                    }
                                }
                            }

                            // Close ('✕') button on top-right on hover
                            Rectangle {
                                id: closeBtn
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.topMargin: -6
                                z: 10
                                width: 22; height: 22; radius: 11
                                visible: hovered
                                color: closeMa.containsMouse ? "#FF453A" : Qt.rgba(0.14, 0.16, 0.22, 0.94)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.38)
                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    color: "#FFFFFF"
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: closeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(mouse) {
                                        mouse.accepted = true;
                                        root.closeWindow(stageItem.addr);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
