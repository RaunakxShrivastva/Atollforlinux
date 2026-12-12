import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

// macOS Mission Control / KDE Overview fullscreen overlay for Atoll (Hyprland + Quickshell).
Scope {
    id: root

    property var hub: null
    property bool open: false
    property bool allDesktops: false

    signal closeRequested()

    // Tell MacGlassHub to keep toplevel captures & wallpaper warm while Overview is open
    Binding {
        target: root.hub
        property: "overviewWantsGeo"
        value: root.open
        when: root.hub !== null
    }

    property real openProg: open ? 1.0 : 0.0
    Behavior on openProg {
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }

    property string searchText: ""
    property int selectedIndex: 0
    property var workspacesData: []
    property var clientsData: []
    property int activeWsId: 1
    property string draggingAddr: ""
    property real dragGlobalX: 0
    property real dragGlobalY: 0
    property int hoveredDropWsId: -1

    onOpenChanged: {
        if (open) {
            searchText = "";
            selectedIndex = 0;
            draggingAddr = "";
            hoveredDropWsId = -1;
            refreshHypr();
        }
    }

    function refreshHypr() {
        wsProc.running = false;
        wsProc.running = true;
        clProc.running = false;
        clProc.running = true;
    }

    function dispatchCmd(luaExpr, stdCmd) {
        var cmd = "hyprctl dispatch \"" + luaExpr + "\" 2>/dev/null | grep -qx 'ok' || hyprctl dispatch " + stdCmd;
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    function focusWindow(addr, wsId) {
        if (!addr) return;
        root.closeRequested();
        if (wsId && wsId > 0) {
            var lua = "function() hl.dispatch(hl.dsp.focus({ workspace = '" + wsId + "' })); hl.dispatch(hl.dsp.focus({ window = 'address:" + addr + "' })) end";
            var std = "workspace " + wsId + " && hyprctl dispatch focuswindow address:" + addr;
            dispatchCmd(lua, std);
        } else {
            dispatchCmd("hl.dsp.focus({ window = 'address:" + addr + "' })", "focuswindow address:" + addr);
        }
    }

    function closeWindow(addr) {
        if (!addr) return;
        dispatchCmd("hl.dsp.window.close({ window = 'address:" + addr + "' })", "closewindow address:" + addr);
        refreshDelayT.restart();
    }

    function switchWorkspace(wsId) {
        if (wsId <= 0) return;
        dispatchCmd("hl.dsp.focus({ workspace = '" + wsId + "' })", "workspace " + wsId);
        root.closeRequested();
    }

    function newEmptyWorkspace() {
        dispatchCmd("hl.dsp.focus({ workspace = 'empty' })", "workspace empty");
        root.closeRequested();
    }

    function moveWindowToWorkspace(addr, wsId) {
        if (!addr || wsId <= 0) return;
        dispatchCmd("hl.dsp.window.move({ workspace = '" + wsId + "', window = 'address:" + addr + "', silent = true })", "movetoworkspacesilent " + wsId + ",address:" + addr);
        refreshDelayT.restart();
    }

    Timer {
        id: refreshDelayT
        interval: 160
        onTriggered: root.refreshHypr()
    }

    // Keep client/workspace list fresh while open
    Timer {
        interval: 900
        repeat: true
        running: root.open
        onTriggered: root.refreshHypr()
    }

    Process {
        id: wsProc
        command: ["sh", "-c", "hyprctl -j activeworkspace; echo '---'; hyprctl -j workspaces"]
        stdout: StdioCollector {
            onStreamFinished: {
                var parts = text.split("---");
                try {
                    if (parts[0] && parts[0].trim()) {
                        var aw = JSON.parse(parts[0].trim());
                        if (aw && aw.id) root.activeWsId = aw.id;
                    }
                    if (parts[1] && parts[1].trim()) {
                        var list = JSON.parse(parts[1].trim()) || [];
                        list = list.filter(function(w) { return w && w.id > 0; });
                        list.sort(function(a, b) { return a.id - b.id; });
                        root.workspacesData = list;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: clProc
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var list = JSON.parse(text.trim()) || [];
                    // Filter mapped, non-hidden windows on normal workspaces
                    var filtered = list.filter(function(c) {
                        return c && c.mapped && !c.hidden && c.workspace && c.workspace.id > 0 && c.size && c.size[0] > 10 && c.size[1] > 10;
                    });
                    // Sort by workspace, then focusHistoryID (most recent first)
                    filtered.sort(function(a, b) {
                        var wa = a.workspace.id, wb = b.workspace.id;
                        if (wa !== wb) return wa - wb;
                        return (a.focusHistoryID || 0) - (b.focusHistoryID || 0);
                    });
                    root.clientsData = filtered;
                } catch (e) {}
            }
        }
    }

    function wallpaperFor(screenName) {
        if (!hub || !hub.wallpaperMap) return "";
        var wm = hub.wallpaperMap;
        return wm["wallpaper.monitors." + screenName] || wm["wallpaper.last"] || wm["wallpaper.default"] || "";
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

    // Build workspace list (ensure activeWsId is always present)
    readonly property var spacesList: {
        var map = {};
        var arr = [];
        for (var i = 0; i < workspacesData.length; i++) {
            var w = workspacesData[i];
            if (!map[w.id]) { map[w.id] = true; arr.push(w); }
        }
        if (activeWsId > 0 && !map[activeWsId]) {
            arr.push({ id: activeWsId, name: String(activeWsId), windows: 0 });
        }
        arr.sort(function(a, b) { return a.id - b.id; });
        return arr;
    }

    // Filtered windows to show in the Exposé grid
    readonly property var visibleWindows: {
        var q = searchText.trim().toLowerCase();
        var out = [];
        for (var i = 0; i < clientsData.length; i++) {
            var c = clientsData[i];
            var wsId = c.workspace ? c.workspace.id : -1;
            if (q === "" && !allDesktops && wsId !== activeWsId) continue;
            if (q !== "") {
                var title = String(c.title || "").toLowerCase();
                var cls = String(c.class || "").toLowerCase();
                var initT = String(c.initialTitle || "").toLowerCase();
                if (title.indexOf(q) < 0 && cls.indexOf(q) < 0 && initT.indexOf(q) < 0) continue;
            }
            out.push(c);
        }
        return out;
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: ovWin
            required property var modelData
            screen: modelData

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "atoll-overview"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            color: "transparent"
            visible: root.open || root.openProg > 0.01

            readonly property string wpPath: root.wallpaperFor(modelData.name)

            // Blurred wallpaper backdrop
            Item {
                anchors.fill: parent
                opacity: root.openProg

                Rectangle {
                    anchors.fill: parent
                    color: "#0b0d12"
                }

                Image {
                    id: wpImg
                    anchors.fill: parent
                    source: ovWin.wpPath !== "" ? ("file://" + ovWin.wpPath) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    visible: false
                }

                MultiEffect {
                    anchors.fill: parent
                    source: wpImg
                    visible: wpImg.status === Image.Ready
                    blurEnabled: true
                    blurMax: 64
                    blur: 0.78
                    autoPaddingEnabled: false
                    scale: 1.06 - 0.04 * root.openProg
                }

                // Smooth dark Liquid Glass scrim so cards & text have crisp contrast
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(0.04, 0.05, 0.08, 0.62) }
                        GradientStop { position: 0.5; color: Qt.rgba(0.05, 0.06, 0.10, 0.54) }
                        GradientStop { position: 1.0; color: Qt.rgba(0.03, 0.04, 0.07, 0.68) }
                    }
                }

                // Click empty backdrop to close
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.closeRequested()
                }
            }

            // Main Mission Control / KDE Overview layout
            Item {
                id: mainArea
                anchors.fill: parent
                opacity: root.openProg
                scale: 1.035 - 0.035 * root.openProg

                // Keyboard navigation
                Keys.onPressed: function(ev) {
                    if (ev.key === Qt.Key_Escape) {
                        if (root.searchText !== "") {
                            root.searchText = "";
                            ev.accepted = true;
                        } else {
                            root.closeRequested();
                            ev.accepted = true;
                        }
                    } else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                        var wins = root.visibleWindows;
                        if (wins.length > 0) {
                            var idx = Math.max(0, Math.min(root.selectedIndex, wins.length - 1));
                            var wWs = wins[idx].workspace ? wins[idx].workspace.id : -1;
                            root.focusWindow(wins[idx].address, wWs);
                        } else {
                            root.closeRequested();
                        }
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Tab) {
                        root.allDesktops = !root.allDesktops;
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Right) {
                        if (root.visibleWindows.length > 0)
                            root.selectedIndex = (root.selectedIndex + 1) % root.visibleWindows.length;
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Left) {
                        if (root.visibleWindows.length > 0)
                            root.selectedIndex = (root.selectedIndex - 1 + root.visibleWindows.length) % root.visibleWindows.length;
                        ev.accepted = true;
                    }
                }

                // ── 1. TOP SPACES / DESKTOPS STRIP (macOS Mission Control) ──
                Item {
                    id: spacesBar
                    anchors.top: parent.top
                    anchors.topMargin: 36
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 112

                    // Top-right toggle pill: Current Desktop / All Desktops
                    Rectangle {
                        id: modeToggle
                        anchors.right: parent.right
                        anchors.rightMargin: 28
                        anchors.verticalCenter: parent.verticalCenter
                        width: modeRow.implicitWidth + 24
                        height: 34
                        radius: 17
                        color: modeMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.10)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.18)

                        Row {
                            id: modeRow
                            anchors.centerIn: parent
                            spacing: 8
                            Rectangle {
                                width: 8; height: 8; radius: 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.allDesktops ? "#64D2FF" : "#FFFFFF"
                            }
                            Text {
                                text: root.allDesktops ? "All Desktops" : "This Desktop"
                                color: "#FFFFFF"
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: modeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.allDesktops = !root.allDesktops
                        }
                    }

                    // Centered horizontal list of Desktop / Workspace cards
                    Flickable {
                        id: spacesFlick
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.leftMargin: 170
                        anchors.right: parent.right
                        anchors.rightMargin: 170
                        contentWidth: spacesRow.implicitWidth
                        clip: true

                        Row {
                            id: spacesRow
                            x: Math.max(0, (spacesFlick.width - width) / 2)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 14

                            Repeater {
                                model: root.spacesList
                                delegate: Item {
                                    id: spCard
                                    required property var modelData
                                    readonly property int wsId: modelData.id
                                    readonly property bool isActive: wsId === root.activeWsId
                                    readonly property bool isDropTarget: root.draggingAddr !== "" && root.hoveredDropWsId === wsId

                                    width: 158
                                    height: 96

                                    // Compute windows belonging to this workspace for mini preview
                                    readonly property var wsWins: {
                                        var out = [];
                                        for (var i = 0; i < root.clientsData.length; i++) {
                                            var c = root.clientsData[i];
                                            if (c.workspace && c.workspace.id === spCard.wsId) out.push(c);
                                        }
                                        return out;
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 12
                                        color: isDropTarget ? Qt.rgba(0.30, 0.65, 1.0, 0.28)
                                                            : (spMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.09))
                                        border.width: isDropTarget ? 2.5 : (isActive ? 2 : 1)
                                        border.color: isDropTarget ? "#64D2FF"
                                                                   : (isActive ? Qt.rgba(1, 1, 1, 0.88) : Qt.rgba(1, 1, 1, 0.20))
                                        scale: isDropTarget ? 1.06 : (spMa.containsMouse ? 1.03 : 1.0)
                                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                        // Mini wallpaper tint inside space card
                                        Image {
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            source: ovWin.wpPath !== "" ? ("file://" + ovWin.wpPath) : ""
                                            fillMode: Image.PreserveAspectCrop
                                            opacity: 0.35
                                            visible: status === Image.Ready
                                        }

                                        // Proportional mini window blocks inside this space
                                        Item {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            Repeater {
                                                model: spCard.wsWins
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    readonly property real sw: Math.max(1, ovWin.modelData.width)
                                                    readonly property real sh: Math.max(1, ovWin.modelData.height)
                                                    x: Math.max(0, ((modelData.at ? modelData.at[0] : 0) / sw) * parent.width)
                                                    y: Math.max(0, ((modelData.at ? modelData.at[1] : 0) / sh) * parent.height)
                                                    width: Math.max(8, Math.min(parent.width - x, ((modelData.size ? modelData.size[0] : 200) / sw) * parent.width))
                                                    height: Math.max(6, Math.min(parent.height - y, ((modelData.size ? modelData.size[1] : 200) / sh) * parent.height))
                                                    radius: 3
                                                    color: Qt.rgba(0.85, 0.90, 0.98, 0.32)
                                                    border.width: 1
                                                    border.color: Qt.rgba(1, 1, 1, 0.38)
                                                }
                                            }
                                        }

                                        // Desktop label pill
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: 6
                                            width: spLbl.implicitWidth + 14
                                            height: 20
                                            radius: 10
                                            color: isActive ? Qt.rgba(0.08, 0.10, 0.16, 0.85) : Qt.rgba(0, 0, 0, 0.55)
                                            Text {
                                                id: spLbl
                                                anchors.centerIn: parent
                                                text: "Desktop " + spCard.wsId
                                                color: "#FFFFFF"
                                                font.pixelSize: 11
                                                font.weight: isActive ? Font.DemiBold : Font.Normal
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: spMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.switchWorkspace(spCard.wsId)
                                    }
                                }
                            }

                            // "+ New Desktop" card
                            Rectangle {
                                width: 92
                                height: 96
                                radius: 12
                                color: newWsMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.22)
                                scale: newWsMa.containsMouse ? 1.03 : 1.0
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "+"
                                        color: "#FFFFFF"
                                        font.pixelSize: 24
                                        font.weight: Font.Light
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "New"
                                        color: Qt.rgba(1, 1, 1, 0.78)
                                        font.pixelSize: 11
                                    }
                                }

                                MouseArea {
                                    id: newWsMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.newEmptyWorkspace()
                                }
                            }
                        }
                    }
                }

                // ── 2. KDE-STYLE SEARCH BAR ──
                Rectangle {
                    id: searchBox
                    anchors.top: spacesBar.bottom
                    anchors.topMargin: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(380, parent.width - 80)
                    height: 38
                    radius: 19
                    color: Qt.rgba(1, 1, 1, 0.12)
                    border.width: 1
                    border.color: searchInput.activeFocus ? Qt.rgba(1, 1, 1, 0.45) : Qt.rgba(1, 1, 1, 0.18)

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "⌕"
                            color: Qt.rgba(1, 1, 1, 0.72)
                            font.pixelSize: 16
                        }

                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 52
                            height: parent.height

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Type to filter windows..."
                                color: Qt.rgba(1, 1, 1, 0.48)
                                font.pixelSize: 13
                                visible: searchInput.text === ""
                            }

                            TextInput {
                                id: searchInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                color: "#FFFFFF"
                                font.pixelSize: 13
                                clip: true
                                focus: root.open
                                onTextChanged: {
                                    root.searchText = text;
                                    root.selectedIndex = 0;
                                }
                                Connections {
                                    target: root
                                    function onOpenChanged() {
                                        if (root.open) {
                                            searchInput.text = "";
                                            searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "✕"
                            color: Qt.rgba(1, 1, 1, 0.75)
                            font.pixelSize: 12
                            visible: searchInput.text !== ""
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                cursorShape: Qt.PointingHandCursor
                                onClicked: searchInput.text = ""
                            }
                        }
                    }
                }

                // ── 3. LIVE EXPOSÉ WINDOW GRID ──
                Item {
                    id: gridArea
                    anchors.top: searchBox.bottom
                    anchors.topMargin: 24
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 42
                    anchors.left: parent.left
                    anchors.leftMargin: 48
                    anchors.right: parent.right
                    anchors.rightMargin: 48

                    readonly property int count: root.visibleWindows.length
                    readonly property int cols: count <= 1 ? 1 : (count <= 2 ? 2 : (count <= 6 ? 3 : 4))
                    readonly property int rows: Math.max(1, Math.ceil(count / cols))
                    readonly property real gap: 22
                    readonly property real cellW: (width - gap * (cols - 1)) / cols
                    readonly property real cellH: (height - gap * (rows - 1)) / rows

                    // Empty state
                    Column {
                        anchors.centerIn: parent
                        spacing: 10
                        visible: gridArea.count === 0
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.searchText !== "" ? "No matching windows" : "Desktop " + root.activeWsId + " is empty"
                            color: Qt.rgba(1, 1, 1, 0.85)
                            font.pixelSize: 18
                            font.weight: Font.Medium
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Click a Desktop above or press Esc to return"
                            color: Qt.rgba(1, 1, 1, 0.52)
                            font.pixelSize: 13
                        }
                    }

                    Repeater {
                        model: root.visibleWindows
                        delegate: Item {
                            id: winCard
                            required property var modelData
                            required property int index

                            readonly property string addr: String(modelData.address || "")
                            readonly property int wsId: modelData.workspace ? modelData.workspace.id : 1
                            readonly property real rawW: Math.max(100, modelData.size ? modelData.size[0] : 800)
                            readonly property real rawH: Math.max(80, modelData.size ? modelData.size[1] : 600)
                            readonly property real aspect: rawW / rawH

                            readonly property int col: index % gridArea.cols
                            readonly property int row: Math.floor(index / gridArea.cols)

                            // Center the last row if it has fewer items than cols
                            readonly property int itemsInThisRow: (row === gridArea.rows - 1) ? (gridArea.count - row * gridArea.cols) : gridArea.cols
                            readonly property real rowOffsetX: ((gridArea.cols - itemsInThisRow) * (gridArea.cellW + gridArea.gap)) / 2

                            readonly property real maxCardW: gridArea.cellW
                            readonly property real maxCardH: gridArea.cellH - 34
                            readonly property real fitW: (maxCardW / maxCardH > aspect) ? (maxCardH * aspect) : maxCardW
                            readonly property real fitH: fitW / aspect

                            x: rowOffsetX + col * (gridArea.cellW + gridArea.gap) + (gridArea.cellW - fitW) / 2
                            y: row * (gridArea.cellH + gridArea.gap) + (maxCardH - fitH) / 2
                            width: fitW
                            height: fitH

                            readonly property bool hovered: cardMa.containsMouse || closeMa.containsMouse || root.selectedIndex === index
                            readonly property bool isDragging: root.draggingAddr === addr

                            z: isDragging ? 500 : (hovered ? 50 : 1)

                            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                            // Card visual container
                            Item {
                                id: cardBody
                                anchors.fill: parent
                                scale: isDragging ? 0.36 : (hovered ? 1.035 : 1.0)
                                opacity: isDragging ? 0.85 : 1.0
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                // Subtle drop shadow
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    anchors.topMargin: 4
                                    radius: 16
                                    color: Qt.rgba(0, 0, 0, hovered ? 0.48 : 0.30)
                                }

                                // Glass card frame with genuinely rounded corners
                                Rectangle {
                                    id: clipFrame
                                    anchors.fill: parent
                                    radius: 18
                                    color: Qt.rgba(0.09, 0.11, 0.16, 0.78)
                                    border.width: hovered ? 2 : 1
                                    border.color: hovered ? Qt.rgba(1, 1, 1, 0.88) : Qt.rgba(1, 1, 1, 0.22)

                                    Item {
                                        id: previewWrap
                                        anchors.fill: parent
                                        anchors.margins: 7

                                        // Fallback icon + class when off-workspace capture hasn't delivered a frame yet
                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 8
                                            visible: !liveCap.hasContent
                                            Image {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: 48; height: 48
                                                source: root.iconForClass(modelData.class)
                                                smooth: true
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: String(modelData.class || "Window")
                                                color: Qt.rgba(1, 1, 1, 0.65)
                                                font.pixelSize: 12
                                            }
                                        }

                                        ScreencopyView {
                                            id: liveCap
                                            anchors.fill: parent
                                            captureSource: (root.open && root.hub) ? root.hub.tlFor(winCard.addr) : null
                                            live: root.open
                                            visible: false
                                        }

                                        Rectangle {
                                            id: capMask
                                            anchors.fill: parent
                                            radius: 13
                                            color: "#ffffff"
                                            visible: false
                                            layer.enabled: true
                                        }

                                        MultiEffect {
                                            anchors.fill: parent
                                            source: liveCap
                                            visible: liveCap.hasContent
                                            maskEnabled: true
                                            maskSource: capMask
                                        }
                                    }
                                }

                                // Workspace badge (top-left) when showing All Desktops or searching
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.margins: 10
                                    visible: root.allDesktops || root.searchText !== ""
                                    width: wsBadgeTxt.implicitWidth + 14
                                    height: 22
                                    radius: 11
                                    color: Qt.rgba(0, 0, 0, 0.68)
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.22)
                                    Text {
                                        id: wsBadgeTxt
                                        anchors.centerIn: parent
                                        text: "Desktop " + winCard.wsId
                                        color: "#FFFFFF"
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                }
                            }

                            // Window title + app icon pill below card
                            Row {
                                anchors.top: cardBody.bottom
                                anchors.topMargin: 8
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 6
                                visible: !isDragging
                                width: Math.min(parent.width, titleLbl.implicitWidth + 24)

                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 16; height: 16
                                    source: root.iconForClass(modelData.class)
                                    smooth: true
                                }
                                Text {
                                    id: titleLbl
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(parent.width - 22, implicitWidth)
                                    text: String(modelData.title || modelData.class || "Window")
                                    color: hovered ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.82)
                                    font.pixelSize: 13
                                    font.weight: hovered ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }
                            }

                            // Click / Middle-click / Drag-to-space MouseArea
                            MouseArea {
                                id: cardMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                property real pressX: 0
                                property real pressY: 0
                                property bool moved: false

                                onPressed: function(mouse) {
                                    if (mouse.button === Qt.MiddleButton) {
                                        root.closeWindow(winCard.addr);
                                        return;
                                    }
                                    pressX = mouse.x;
                                    pressY = mouse.y;
                                    moved = false;
                                }

                                onPositionChanged: function(mouse) {
                                    if (!(mouse.buttons & Qt.LeftButton)) return;
                                    if (!moved && (Math.abs(mouse.x - pressX) > 18 || Math.abs(mouse.y - pressY) > 18)) {
                                        moved = true;
                                        root.draggingAddr = winCard.addr;
                                    }
                                    if (moved) {
                                        var pt = winCard.mapToItem(mainArea, mouse.x, mouse.y);
                                        root.dragGlobalX = pt.x;
                                        root.dragGlobalY = pt.y;
                                        // Hit-test against spacesRow items
                                        var hitWs = -1;
                                        for (var i = 0; i < spacesRow.children.length; i++) {
                                            var ch = spacesRow.children[i];
                                            if (!ch || ch.wsId === undefined) continue;
                                            var spPt = mainArea.mapToItem(ch, pt.x, pt.y);
                                            if (spPt.x >= 0 && spPt.x <= ch.width && spPt.y >= 0 && spPt.y <= ch.height) {
                                                hitWs = ch.wsId;
                                                break;
                                            }
                                        }
                                        root.hoveredDropWsId = hitWs;
                                    }
                                }

                                onReleased: function(mouse) {
                                    if (mouse.button !== Qt.LeftButton) return;
                                    if (moved) {
                                        var dropWs = root.hoveredDropWsId;
                                        root.draggingAddr = "";
                                        root.hoveredDropWsId = -1;
                                        moved = false;
                                        if (dropWs > 0) {
                                            root.moveWindowToWorkspace(winCard.addr, dropWs);
                                        } else if (Math.abs(mouse.x - pressX) < 35 && Math.abs(mouse.y - pressY) < 35) {
                                            root.focusWindow(winCard.addr, winCard.wsId);
                                        }
                                    } else {
                                        root.focusWindow(winCard.addr, winCard.wsId);
                                    }
                                }
                            }

                            // Floating Close ('×') button placed AFTER cardMa so it receives clicks first
                            Rectangle {
                                id: closeBtn
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: -8
                                z: 10
                                width: 28; height: 28; radius: 14
                                visible: hovered && !isDragging
                                color: closeMa.containsMouse ? "#FF453A" : Qt.rgba(0.14, 0.16, 0.22, 0.92)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.38)
                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    color: "#FFFFFF"
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: closeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(mouse) {
                                        mouse.accepted = true;
                                        root.closeWindow(winCard.addr);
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
