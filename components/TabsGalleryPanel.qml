import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../theme"
import "../services"

// 1:1 Vorssaint Section Gallery
// Pure pitch-black notch surface (NO glass panel, NO inner background).
// Features:
// - Home is FIRST item.
// - Tools tile placed next to Downloads, opening Tools sub-sheet (Caffeine, Color Picker, Capture, Record).
// - Visible 📌 Pin Button on EVERY tile for 1-click pinning to outside side bar.
// - Hold & drag reordering between tiles.
// - Drag left to pin to outside.
// - Back chevron (‹) and "Find a section" search pill with keyboard focus.
Item {
    id: root

    property string activeTab: "HOME"
    property var caffeinateService: null

    signal tabSelected(string tab)
    signal closeRequested()
    signal colorPickerRequested()

    readonly property bool searchHasFocus: searchBox.activeFocus

    implicitWidth: 540
    implicitHeight: 260
    clip: true

    property bool isDraggingAny: false
    property string draggingId: ""
    property bool showingToolsSubSheet: false

    // Primary sections (Home is FIRST)
    readonly property var defaultItems: [
        { id: "HOME",        title: "Home",        icon: "house.fill",                tint: "#0a84ff", isTab: true },
        { id: "CHAT",        title: "AI Chat",     icon: "quote.bubble",              tint: "#34d399", isTab: true },
        { id: "CONTROLS",    title: "Controls",    icon: "switch.2",                  tint: "#ffffff", isTab: true },
        { id: "NOWPLAYING",  title: "Now Playing", icon: "music.note",                tint: "#ff2d55", isTab: true },
        { id: "TIMER",       title: "Timer",       icon: "timer",                     tint: "#ff9f0a", isTab: true },
        { id: "TERMINAL",    title: "Terminal",    icon: "apple.terminal",            tint: "#64d2ff", isTab: true },
        { id: "SHELF",       title: "Files",       icon: "tray.fill",                 tint: "#ffffff", isTab: true },
        { id: "STATS",       title: "System",      icon: "speedometer",               tint: "#ffffff", isTab: true },
        { id: "USAGE",       title: "AI Usage",    icon: "chart.bar.doc.horizontal",  tint: "#5e5ce6", isTab: true },
        { id: "NOTES",       title: "Notes",       icon: "note.text",                 tint: "#ffd60a", isTab: true },
        { id: "CLIPBOARD",   title: "Clipboard",   icon: "doc.on.clipboard",          tint: "#32d74b", isTab: true },
        { id: "DOWNLOADS",   title: "Downloads",   icon: "arrow.down.circle",         tint: "#0a84ff", isTab: true },
        { id: "SNIPPETS",    title: "Snippets",    icon: "doc.on.doc",                tint: "#ff9f0a", isTab: true },
        { id: "SCRATCHPAD",  title: "Scratchpad",  icon: "doc.richtext",              tint: "#ffd60a", isTab: true },
        { id: "TELEPROMPTER",title: "Prompter",    icon: "mic.fill",                  tint: "#30d158", isTab: true },
        { id: "TOOLS",       title: "Tools",       icon: "wand.and.stars",            tint: "#ff9f0a", isTab: false }
    ]

    // Tools sub-sheet utilities (Caffeine, Color Picker, Capture, Record)
    readonly property var toolItems: [
        { id: "CAFFEINE",    title: "Caffeine",      icon: (caffeinateService && caffeinateService.active) ? "cup.and.saucer.fill" : "cup.and.saucer", tint: "#ff9f0a" },
        { id: "COLORPICKER", title: "Color Picker",  icon: "eyedropper",                tint: "#ff2d55" },
        { id: "CAPTURE",     title: "Capture",       icon: "camera",                    tint: "#64d2ff" },
        { id: "RECORD",      title: "Record Screen", icon: "record.circle",             tint: "#ff453a" }
    ]

    function getInitialItems() {
        var saved = Settings.atollSectionsOrder;
        if (!saved) return defaultItems.slice();
        var ids = saved.split(",").map(function(s) { return s.trim(); });
        var map = {};
        for (var i = 0; i < defaultItems.length; i++) {
            map[defaultItems[i].id] = defaultItems[i];
        }
        var res = [];
        for (var j = 0; j < ids.length; j++) {
            if (map[ids[j]]) {
                res.push(map[ids[j]]);
                delete map[ids[j]];
            }
        }
        for (var k = 0; k < defaultItems.length; k++) {
            if (map[defaultItems[k].id]) {
                res.push(map[defaultItems[k].id]);
            }
        }
        return res;
    }

    // Dynamic list holding items for reordering
    property var activeItemsList: getInitialItems()

    function filteredItems() {
        var list = root.showingToolsSubSheet ? toolItems : root.activeItemsList;
        var q = searchBox.text.trim().toLowerCase();
        if (!q) return list;
        return list.filter(function(m) {
            return m.title.toLowerCase().indexOf(q) !== -1 || m.id.toLowerCase().indexOf(q) !== -1;
        });
    }

    function swapPositions(fromIdx, toIdx) {
        if (fromIdx < 0 || fromIdx >= activeItemsList.length || toIdx < 0 || toIdx >= activeItemsList.length) return;
        var copy = activeItemsList.slice();
        var item = copy.splice(fromIdx, 1)[0];
        copy.splice(toIdx, 0, item);
        activeItemsList = copy;
        Settings.saveSectionsOrder(activeItemsList.map(function(m) { return m.id; }));
    }

    // Shelf Drag Drop Zone Indicator (appears when dragging a tile towards the pinned side)
    Rectangle {
        id: dropZoneIndicator
        readonly property bool isLeft: Settings.sideWidgetsSide === "left"
        anchors.left: isLeft ? parent.left : undefined
        anchors.right: isLeft ? undefined : parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: 4
        width: 34
        radius: 12
        visible: root.isDraggingAny
        color: Qt.rgba(0.04, 0.52, 1.0, 0.28)
        border.color: "#0a84ff"
        border.width: 1.5
        z: 30

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 4
            Text { text: "📌"; font.pixelSize: 12; Layout.alignment: Qt.AlignHCenter }
            Text {
                text: "P\nI\nN"
                font.pixelSize: 9
                font.bold: true
                color: "#ffffff"
                horizontalAlignment: Text.AlignHCenter
                Layout.alignment: Qt.AlignHCenter
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 4
        anchors.bottomMargin: 6
        spacing: 8

        // ── 1. Top Header: Back Chevron + Search Pill / Sub-sheet indicator ──
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Back Arrow Button
            Rectangle {
                width: 28
                height: 28
                radius: 14
                color: backMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "‹"
                    font.pixelSize: 20
                    font.bold: true
                    color: "#ffffff"
                }

                MouseArea {
                    id: backMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.showingToolsSubSheet) {
                            root.showingToolsSubSheet = false;
                        } else {
                            root.closeRequested();
                        }
                    }
                }
            }

            // "Find a section" Search Pill or Tools Title
            Rectangle {
                width: 170
                height: 28
                radius: 14
                color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.color: searchBox.activeFocus ? "#ffffff" : Qt.rgba(1.0, 1.0, 1.0, 0.14)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    Text {
                        text: root.showingToolsSubSheet ? "🪄" : "🔍"
                        font.pixelSize: 11
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.5)
                    }

                    TextInput {
                        id: searchBox
                        visible: !root.showingToolsSubSheet
                        Layout.fillWidth: true
                        color: "#ffffff"
                        font.family: Typography.family
                        font.pixelSize: 11
                        clip: true
                        selectByMouse: true
                        activeFocusOnTab: true

                        Text {
                            text: "Find a section"
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.40)
                            font.family: Typography.family
                            font.pixelSize: 11
                            visible: !searchBox.text
                        }
                    }

                    Text {
                        visible: root.showingToolsSubSheet
                        text: "Tools & Utilities"
                        color: "#ffffff"
                        font.family: Typography.family
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: root.showingToolsSubSheet ? Qt.ArrowCursor : Qt.IBeamCursor
                    onClicked: {
                        if (!root.showingToolsSubSheet) searchBox.forceActiveFocus();
                    }
                }
            }

            // Sub-sheet back button if inside tools
            Text {
                visible: root.showingToolsSubSheet
                text: "‹ Back to Sections"
                font.family: Typography.family
                font.pixelSize: 11
                color: Qt.rgba(1.0, 1.0, 1.0, 0.55)
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showingToolsSubSheet = false
                }
            }

            Item { Layout.fillWidth: true }
        }

        // ── 2. 5-Column GridView (Vorssaint Arrangement) ──
        GridView {
            id: gridView
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: Math.floor(width / (root.showingToolsSubSheet ? 4 : 5))
            cellHeight: 72

            model: root.filteredItems()

            delegate: Item {
                id: dItem
                required property var modelData
                required property int index
                width: gridView.cellWidth
                height: gridView.cellHeight

                readonly property bool isCurrent: (modelData.id === "HOME" && root.activeTab === "HOME")
                    || (modelData.id === "NOWPLAYING" && root.activeTab === "HOME")
                    || (modelData.isTab && root.activeTab === modelData.id)
                readonly property bool isPinned: Settings.isAtollWidgetPinned(modelData.id)
                readonly property bool isCaffActive: modelData.id === "CAFFEINE" && caffeinateService && caffeinateService.active

                Rectangle {
                    id: tileCard
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: 12

                    color: (dItem.isCurrent || dItem.isCaffActive)
                        ? Qt.rgba(1.0, 1.0, 1.0, 0.16)
                        : (tileMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.10) : Qt.rgba(1.0, 1.0, 1.0, 0.05))
                    border.color: (dItem.isCurrent || dItem.isCaffActive)
                        ? "#ffffff"
                        : (dItem.isPinned ? "#0a84ff" : (tileMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.25) : Qt.rgba(1.0, 1.0, 1.0, 0.08)))
                    border.width: (dItem.isCurrent || dItem.isCaffActive) ? 1.5 : (dItem.isPinned ? 1.5 : 1)

                    scale: tileMouse.pressed ? 0.96 : (tileMouse.containsMouse ? 1.02 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 90 } }
                    Behavior on color { ColorAnimation { duration: 110 } }
                    Behavior on border.color { ColorAnimation { duration: 110 } }

                    // Active Checkmark Badge (Top-Right, matching reference image)
                    Rectangle {
                        visible: dItem.isCurrent || dItem.isCaffActive
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 5
                        width: 14
                        height: 14
                        radius: 7
                        color: "#ffffff"
                        z: 15

                        Text {
                            anchors.centerIn: parent
                            text: "✓"
                            font.pixelSize: 9
                            font.bold: true
                            color: "#000000"
                        }
                    }

                    // ── 📌 Explicit Pin Button on EVERY Card (Top-Left) ──
                    Rectangle {
                        id: pinBtn
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.margins: 4
                        width: 18
                        height: 18
                        radius: 9
                        color: dItem.isPinned
                            ? (Settings.accent || "#0a84ff")
                            : (pinMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.25) : Qt.rgba(1.0, 1.0, 1.0, 0.10))
                        border.color: dItem.isPinned ? "#ffffff" : (pinMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.40) : "transparent")
                        border.width: dItem.isPinned ? 1.2 : (pinMouse.containsMouse ? 1 : 0)
                        z: 20

                        Text {
                            anchors.centerIn: parent
                            text: "📌"
                            font.pixelSize: 8
                            opacity: dItem.isPinned ? 1.0 : (pinMouse.containsMouse ? 1.0 : 0.65)
                        }

                        MouseArea {
                            id: pinMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            preventStealing: true
                            onClicked: {
                                mouse.accepted = true;
                                Settings.toggleAtollPinnedWidget(dItem.modelData.id);
                            }
                        }
                    }

                    // Tile Content: Icon at top + Title below (No keyboard shortcuts)
                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - 8
                        spacing: 4

                        SvgIcon {
                            iconName: dItem.modelData.icon
                            size: 19
                            color: (dItem.isCurrent || dItem.isCaffActive) ? "#ffffff" : dItem.modelData.tint
                            Layout.alignment: Qt.AlignHCenter
                        }

                        Text {
                            text: dItem.modelData.title
                            font.family: Typography.family
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            Layout.alignment: Qt.AlignHCenter
                        }
                    }

                    // Drag & Click Handler:
                    // - Dragging left (x < -35) pins to outside shelf!
                    // - Dragging over other tiles swaps positions for hold-and-drag reordering!
                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        drag.target: tileCard
                        drag.axis: Drag.XAndYAxis
                        drag.minimumX: -160
                        drag.maximumX: 160
                        drag.minimumY: -80
                        drag.maximumY: 80

                        property int startIdx: dItem.index

                        onPressed: {
                            root.isDraggingAny = true;
                            root.draggingId = dItem.modelData.id;
                            startIdx = dItem.index;
                        }

                        onReleased: {
                            root.isDraggingAny = false;
                            var isLeft = Settings.sideWidgetsSide === "left";
                            if ((isLeft && tileCard.x < -30) || (!isLeft && tileCard.x > 30)) {
                                // Dragged out towards outside pinned shelf! Pin it!
                                if (!Settings.isAtollWidgetPinned(dItem.modelData.id)) {
                                    Settings.toggleAtollPinnedWidget(dItem.modelData.id);
                                }
                            } else if (!root.showingToolsSubSheet) {
                                // Reorder detection based on drop delta
                                var colDelta = Math.round(tileCard.x / gridView.cellWidth);
                                var rowDelta = Math.round(tileCard.y / gridView.cellHeight);
                                var targetIdx = startIdx + colDelta + rowDelta * 5;
                                if (targetIdx !== startIdx && targetIdx >= 0 && targetIdx < root.activeItemsList.length) {
                                    root.swapPositions(startIdx, targetIdx);
                                }
                            }
                            tileCard.x = 0;
                            tileCard.y = 0;
                        }

                        onClicked: {
                            if (dItem.modelData.id === "TOOLS") {
                                root.showingToolsSubSheet = true;
                            } else if (dItem.modelData.id === "COLORPICKER") {
                                root.colorPickerRequested();
                                root.closeRequested();
                            } else if (dItem.modelData.id === "CAFFEINE") {
                                if (caffeinateService) caffeinateService.toggle();
                            } else if (dItem.modelData.id === "CAPTURE") {
                                Quickshell.execDetached(["bash", "-c", "grim ~/Pictures/Screenshot_$(date +%Y%m%d_%H%M%S).png"]);
                                root.closeRequested();
                            } else if (dItem.modelData.id === "RECORD") {
                                Quickshell.execDetached(["bash", "-c", "wf-recorder -f ~/Videos/Record_$(date +%Y%m%d_%H%M%S).mp4 2>/dev/null"]);
                                root.closeRequested();
                            } else if (dItem.modelData.id === "NOWPLAYING") {
                                root.tabSelected("HOME");
                                root.closeRequested();
                            } else {
                                root.tabSelected(dItem.modelData.id);
                                root.closeRequested();
                            }
                        }
                    }
                }
            }
        }
    }
}
