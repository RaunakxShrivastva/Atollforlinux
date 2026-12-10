import QtQuick
import QtQuick.Layouts
import "../../../services"
import "header"
import "capsules"
import "modules"

Item {
    id: root

    // Public API
    property bool wantsKeyboard: expanded && (activeModule === "clipboard" || activeModule === "scratchpad" || showingSections)
    signal settingsRequested()
    signal colorPickerPanelRequested()
    signal clipboardPanelRequested()

    property bool expanded: Settings.vorssaintExpanded
    property bool showingSections: Settings.vorssaintShowingSections
    property bool pinned: Settings.vorssaintPinned
    readonly property string activeModule: Settings.vorssaintActiveModule || "music"
    property string silhouette: Settings.vorssaintSilhouette // "capsule" or "notch"
    readonly property bool isHoveredOverIsland: islandHover.hovered || quickAccessHover.hovered || bridgeHover.hovered

    // Geometry calculation - Adaptive per module (1:1 macOS Vorssaint)
    readonly property real openW: {
        if (Settings.vorssaintSize === "custom") return Settings.vorssaintCustomWidth;
        if (root.showingSections) return 510;
        switch (root.activeModule) {
            case "music": return 430;
            case "controls": return 460;
            case "timer": return 420;
            case "mixer": return 520;
            case "system": return 500;
            case "captures": return 520;
            case "calendar": return 520;
            case "tools": return 500;
            default: return 480;
        }
    }

    readonly property real openH: {
        if (Settings.vorssaintSize === "custom") return Settings.vorssaintCustomHeight;
        if (root.showingSections) return 275;
        switch (root.activeModule) {
            case "music": return (moduleLoader.item && moduleLoader.item.showLyrics) ? 420 : 186;
            case "controls": return 210;
            case "timer": return 170;
            case "mixer": return 295;
            case "system": return 285;
            case "captures": return 320;
            case "calendar": return 320;
            case "tools": return 260;
            case "files": return 220;
            case "notifications": return 260;
            case "scratchpad": return 290;
            case "camera": return 280;
            case "clipboard": return 320;
            default: return 260;
        }
    }

    readonly property real closedW: root.silhouette === "notch" 
        ? Math.max(214, capsuleHost.implicitWidth + 32)
        : Math.max(160, capsuleHost.implicitWidth + 24)
    readonly property real closedH: 34

    width: root.expanded ? openW : closedW
    height: root.expanded ? openH : closedH

    Behavior on width {
        NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.05 }
    }
    Behavior on height {
        NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.05 }
    }

    // Hover delay timers
    Timer {
        id: hoverOpenTimer
        interval: Math.max(50, Math.round(Settings.vorssaintHoverDelay * 1000))
        repeat: false
        onTriggered: {
            if (islandHover.hovered && Settings.vorssaintOpenOnHover) {
                Settings.setVorssaintExpanded(true);
            }
        }
    }

    Timer {
        id: hoverCloseTimer
        interval: Math.max(350, Math.round(Settings.vorssaintCloseDelay * 1000))
        repeat: false
        onTriggered: {
            if (!root.isHoveredOverIsland && !root.pinned && !contextMenu.visible) {
                Settings.setVorssaintExpanded(false);
                Settings.setVorssaintShowingSections(false);
                if (Settings.vorssaintReturnHome) {
                    root.activeModule = Settings.vorssaintHomeModule;
                }
            }
        }
    }

    // Outer Ambient Shadow Glow
    Rectangle {
        anchors.fill: surface
        anchors.margins: -4
        radius: root.expanded ? 32 : (root.silhouette === "notch" ? 18 : 17)
        color: "transparent"
        border.color: Qt.rgba(0.0, 0.0, 0.0, 0.45)
        border.width: 4
        opacity: root.expanded ? 0.85 : 0.4
    }

    // ── Continuous Hover Corridor between Island & Quick Access Buttons ──
    Item {
        id: hoverBridge
        anchors.right: surface.left
        anchors.left: quickAccessColumn.left
        anchors.leftMargin: -14
        anchors.top: surface.top
        anchors.bottom: surface.bottom
        visible: root.expanded
        z: 14

        HoverHandler {
            id: bridgeHover
            onHoveredChanged: {
                if (hovered) {
                    hoverCloseTimer.stop();
                } else if (root.expanded && !root.pinned && !root.isHoveredOverIsland) {
                    hoverCloseTimer.restart();
                }
            }
        }
    }

    // ── Floating Quick-Access Bubble Widgets (1:1 macOS Vorssaint) ──
    Column {
        id: quickAccessColumn

        HoverHandler {
            id: quickAccessHover
            onHoveredChanged: {
                if (hovered) {
                    hoverCloseTimer.stop();
                } else if (root.expanded && !root.pinned && !root.isHoveredOverIsland) {
                    hoverCloseTimer.restart();
                }
            }
        }
        anchors.right: surface.left
        anchors.rightMargin: 12
        anchors.top: surface.top
        anchors.topMargin: root.silhouette === "notch" ? 8 : 4
        spacing: 10
        visible: root.expanded
        opacity: root.expanded ? 1.0 : 0.0
        scale: root.expanded ? 1.0 : 0.6
        z: 15

        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }

        Repeater {
            model: Settings.vorssaintQuickButtons

            Rectangle {
                id: bubbleItem
                required property var modelData
                required property int index

                readonly property string actionId: bubbleItem.modelData
                readonly property bool isSelected: {
                    if (actionId === "explore") return root.showingSections;
                    return !root.showingSections && root.activeModule === actionId;
                }
                readonly property bool hovered: bubbleMouse.containsMouse
                readonly property bool pressed: bubbleMouse.pressed

                width: 44
                height: 44
                radius: 22
                color: hovered ? Qt.rgba(0.22, 0.22, 0.26, 0.96) : Qt.rgba(0.08, 0.08, 0.10, 0.94)
                border.color: isSelected ? "#ffffff" : (hovered ? Qt.rgba(1.0, 1.0, 1.0, 0.35) : Qt.rgba(1.0, 1.0, 1.0, 0.14))
                border.width: isSelected ? 1.5 : 1

                scale: pressed ? 0.92 : (hovered ? 1.05 : 1.0)
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                readonly property bool isTimerActive: bubbleItem.actionId === "timer" && Boolean(typeof VorssaintTimerService !== "undefined" && VorssaintTimerService.isRunning && VorssaintTimerService.secondsRemaining > 0)

                // Timer Active Progress Ring / Countdown
                Rectangle {
                    visible: bubbleItem.isTimerActive
                    anchors.fill: parent
                    anchors.margins: -1
                    radius: 23
                    color: "transparent"
                    border.color: "#ff9f0a"
                    border.width: 1.5
                }

                // Bubble Glyph / Content
                Item {
                    anchors.fill: parent

                    // For Timer: show remaining minutes if running
                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: bubbleItem.isTimerActive
                        spacing: 0
                        Text {
                            text: (typeof VorssaintTimerService !== "undefined" && VorssaintTimerService.secondsRemaining > 0)
                                ? Math.ceil(VorssaintTimerService.secondsRemaining / 60) + "m"
                                : "0m"
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            color: "#ff9f0a"
                            Layout.alignment: Qt.AlignHCenter
                        }
                    }

                    // 1:1 macOS 4-square App Grid for explore when not in sections
                    Grid {
                        anchors.centerIn: parent
                        columns: 2
                        spacing: 2.5
                        visible: !bubbleItem.isTimerActive && bubbleItem.actionId === "explore" && !root.showingSections

                        Repeater {
                            model: 4
                            Rectangle {
                                width: 5.5
                                height: 5.5
                                radius: 1.5
                                color: bubbleItem.isSelected ? "#ffffff" : Qt.rgba(1.0, 1.0, 1.0, 0.90)
                            }
                        }
                    }

                    // Return Arrow or SF Symbol (visible when timer is idle or for any other action)
                    Text {
                        anchors.centerIn: parent
                        visible: !bubbleItem.isTimerActive && !(bubbleItem.actionId === "explore" && !root.showingSections)
                        text: root.bubbleGlyph(bubbleItem.actionId)
                        font.pixelSize: bubbleItem.actionId === "explore" ? 17 : 18
                        font.weight: Font.DemiBold
                        color: bubbleItem.isSelected ? "#ffffff" : Qt.rgba(1.0, 1.0, 1.0, 0.90)
                    }
                }

                MouseArea {
                    id: bubbleMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor

                    onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton) {
                            if (bubbleItem.actionId !== "explore") {
                                Settings.toggleQuickButton(bubbleItem.actionId);
                            }
                        } else {
                            if (bubbleItem.actionId === "explore") {
                                Settings.toggleVorssaintSections();
                            } else {
                                if (root.activeModule === bubbleItem.actionId && !root.showingSections) {
                                    if (bubbleItem.actionId === "timer" && typeof VorssaintTimerService !== "undefined") {
                                        VorssaintTimerService.togglePause();
                                    } else {
                                        Settings.toggleVorssaintSections();
                                    }
                                } else {
                                    Settings.setVorssaintActiveModule(bubbleItem.actionId);
                                    Settings.setVorssaintShowingSections(false);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Authentic Island Surface Shape (Notch shoulders with cubic bezier curves vs Capsule Squircle)
    VorssaintNotchShape {
        id: surface
        anchors.fill: parent
        attached: root.silhouette === "notch"
        radius: root.expanded ? 28 : (root.silhouette === "notch" ? 18 : 17)
        fillColor: Settings.vorssaintLiquidGlass ? Qt.rgba(0.07, 0.07, 0.09, 0.94) : "#000000"
        strokeColor: Settings.vorssaintOutlineEnabled ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : "transparent"
        strokeWidth: Settings.vorssaintOutlineEnabled ? 1 : 0
        z: 0

        Behavior on fillColor { ColorAnimation { duration: 200 } }
        Behavior on radius { NumberAnimation { duration: 250; easing.type: Easing.OutQuad } }

        // Top Glass Sheen Highlight
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.silhouette === "notch" ? surface.shoulder : 0
            anchors.rightMargin: root.silhouette === "notch" ? surface.shoulder : 0
            height: root.expanded ? 60 : parent.height
            radius: surface.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.12) }
                GradientStop { position: 0.6; color: Qt.rgba(1.0, 1.0, 1.0, 0.02) }
                GradientStop { position: 1.0; color: "transparent" }
            }
            z: 2
            visible: Settings.vorssaintLiquidGlass
        }

        // COMPACT MODE: Resting Capsule Host
        VorssaintCapsuleHost {
            id: capsuleHost
            anchors.centerIn: parent
            visible: !root.expanded
            opacity: root.expanded ? 0.0 : 1.0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            z: 5
        }

        // EXPANDED MODE: Main Body (No duplicate top header, authentic macOS Vorssaint)
        Item {
            anchors.fill: parent
            anchors.leftMargin: root.silhouette === "notch" ? surface.shoulder : 0
            anchors.rightMargin: root.silhouette === "notch" ? surface.shoulder : 0
            anchors.topMargin: root.silhouette === "notch" ? 4 : 0
            visible: root.expanded
            opacity: root.expanded ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 200 } }
            z: 5

            // Sections Gallery View
            VorssaintSectionsView {
                anchors.fill: parent
                visible: root.showingSections
                onModuleSelected: function(mod) {
                    Settings.setVorssaintActiveModule(mod);
                    Settings.setVorssaintShowingSections(false);
                }
            }

            // Active Module Content Loader
            Loader {
                id: moduleLoader
                anchors.fill: parent
                visible: !root.showingSections
                source: root.moduleSource(root.activeModule)
            }
        }
    }

    // Continuous unified hover detection encompassing surface, corridor, and quick access buttons
    Item {
        id: unifiedHoverRegion
        anchors.fill: parent
        anchors.leftMargin: root.expanded ? -72 : 0
        anchors.rightMargin: root.expanded ? -20 : 0
        anchors.bottomMargin: root.expanded ? 20 : 0
        z: 0

        HoverHandler {
            id: islandHover
            onHoveredChanged: {
                if (hovered) {
                    hoverCloseTimer.stop();
                    if (!root.expanded) hoverOpenTimer.restart();
                } else {
                    hoverOpenTimer.stop();
                    // Keep notch open on hover exit — closes when clicking outside the notch
                }
            }
        }
    }

    // Context Menu Handler
    MouseArea {
        id: contextMouse
        anchors.fill: parent
        acceptedButtons: root.expanded ? Qt.RightButton : (Qt.LeftButton | Qt.RightButton)
        z: root.expanded ? 1 : 10

        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
                contextMenu.popup();
            } else if (!root.expanded) {
                Settings.setVorssaintShowingSections(false);
                Settings.setVorssaintActiveModule(Settings.vorssaintHomeModule || "controls");
                Settings.setVorssaintExpanded(true);
            }
        }
    }

    // Secondary Right-Click Context Menu
    VorssaintContextMenu {
        id: contextMenu
        pinned: root.pinned
        onPinToggled: root.pinned = !root.pinned
        onSettingsRequested: root.settingsRequested()
        onCollapseRequested: {
            Settings.setVorssaintExpanded(false);
            Settings.setVorssaintShowingSections(false);
        }
    }

    function moduleSource(mod) {
        switch (mod) {
            case "music": return "modules/VorssaintMusicView.qml";
            case "controls": return "modules/VorssaintControlsView.qml";
            case "mixer": return "modules/VorssaintMixerView.qml";
            case "agents": return "modules/VorssaintAgentsView.qml";
            case "calendar": return "modules/VorssaintCalendarView.qml";
            case "timer": return "modules/VorssaintTimerView.qml";
            case "system": return "modules/VorssaintSystemView.qml";
            case "captures": return "modules/VorssaintCapturesView.qml";
            case "clipboard": return "modules/VorssaintClipboardView.qml";
            case "files": return "modules/VorssaintFilesView.qml";
            case "downloads": return "modules/VorssaintDownloadsView.qml";
            case "camera": return "modules/VorssaintCameraView.qml";
            case "notifications": return "modules/VorssaintNotificationsView.qml";
            case "scratchpad": return "modules/VorssaintScratchpadView.qml";
            case "tools": return "modules/VorssaintToolsView.qml";
            case "watch": return "modules/VorssaintWatchView.qml";
            default: return "modules/VorssaintControlsView.qml";
        }
    }
    function bubbleGlyph(actionId) {
        if (actionId === "explore") return root.showingSections ? "↩" : "⊞";
        if (actionId === "timer") return "⏱";
        if (actionId === "mixer") return "🔊";
        if (actionId === "controls") return "🎛";
        if (actionId === "music") return "🎵";
        if (actionId === "captures") return "📷";
        if (actionId === "files") return "📥";
        if (actionId === "system") return "⚡";
        if (actionId === "tools") return "🪄";
        if (actionId === "notifications") return "🔔";
        if (actionId === "camera") return "🎥";
        if (actionId === "scratchpad") return "📝";
        return "✦";
    }

}
