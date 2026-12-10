import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

// Atoll Native Dock: Complete 1:1 port of Ryoku's "ii" Dock, "Python" Dock & customized Hyprland macOS Dock.
// Includes Modular Islands Mode, Real macOS 3D Glass Trash Can, 3D Weather Icons, Live Digital Clock,
// Battery Status Pill, Tasks Widget, Phone Mirror Widget, Embedded Media Widget, Live Window Previews,
// Hover Magnification Wave Physics, Wayland Toplevel Management, and Full Atoll Customization.
PanelWindow {
    id: dockWindow

    property var targetScreen: null

    SystemMonitorService {
        id: sysmon
    }
    screen: targetScreen ? targetScreen : (Quickshell.screens && Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)

    WlrLayershell.namespace: "atoll-dock"
    WlrLayershell.layer: WlrLayer.Top
    exclusionMode: ExclusionMode.Ignore

    color: "transparent"
    visible: Settings.dockEnabled

    // Style Modes
    readonly property bool isIiStyle: Settings.dockStyle === "ii"
    readonly property bool isHyprland: Settings.dockStyle === "hyprland"
    readonly property bool isPython: Settings.dockStyle === "python"
    readonly property bool isIslands: Settings.dockIslands && isIiStyle

    // Dock position anchors
    readonly property bool isBottom: Settings.dockPosition === "bottom"
    readonly property bool isTop: Settings.dockPosition === "top"
    readonly property bool isLeft: Settings.dockPosition === "left"
    readonly property bool isRight: Settings.dockPosition === "right"

    anchors {
        bottom: isBottom
        top: isTop
        left: isLeft ? true : (isBottom || isTop ? false : false)
        right: isRight ? true : (isBottom || isTop ? false : false)
    }

    // Auto-computed dimensions giving ample space for hover magnification and live preview popup
    readonly property int baseItemSize: Settings.dockSize
    readonly property real maxScale: Settings.dockMagnify ? Math.max(1.0, Settings.dockHoverScale) : 1.0
    readonly property int maxExpandedExtra: Math.round(baseItemSize * (maxScale - 1.0))

    implicitHeight: baseItemSize + maxExpandedExtra + 140
    implicitWidth: Math.max(dockHostContainer.width + 80, 520)

    // Mask to strictly confine click inputs to the active dock platter areas
    Item {
        id: dockInputRegion
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: dockHostContainer.width + 32
        height: dockHostContainer.height + maxExpandedExtra + 32
    }

    mask: Region {
        item: dockInputRegion
    }

    // Autohide state
    property bool autohideActive: Settings.dockAutohide || Settings.dockAlwaysHide || Settings.dockDodgeWindows
    property bool isHovered: dockMouseArea.containsMouse || revealArea.containsMouse || contextMenu.visible
    property bool isRevealed: !autohideActive || isHovered

    Timer {
        id: hideDelayTimer
        interval: Settings.dockAutohideDelay || 1000
        repeat: false
        onTriggered: {
            if (!dockWindow.isHovered) {
                dockWindow.isRevealed = false;
            }
        }
    }

    onIsHoveredChanged: {
        if (isHovered) {
            hideDelayTimer.stop();
            isRevealed = true;
        } else if (autohideActive) {
            hideDelayTimer.restart();
        }
    }

    // Edge reveal sensor when autohidden
    MouseArea {
        id: revealArea
        enabled: dockWindow.autohideActive && !dockWindow.isRevealed
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 10
        hoverEnabled: true
        z: 99
    }

    // Context menu and preview state
    property var contextMenuItem: null
    property var previewItem: null

    // Live clock ticker
    property var currentTime: new Date()
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: dockWindow.currentTime = new Date()
    }

    // Helper styling functions
    function platterRadius() {
        if (dockWindow.isHyprland) return 18;
        if (dockWindow.isIiStyle) return Settings.dockCornerRadius || 18;
        return Math.round((dockWindow.baseItemSize + 14) / 2);
    }

    function platterBgColor() {
        if (dockWindow.isHyprland) return Qt.rgba(0.08, 0.10, 0.16, 0.60);
        if (dockWindow.isPython) return Qt.rgba(0.09, 0.09, 0.11, 0.82);
        return Qt.rgba(0.09, 0.11, 0.17, 0.75); // ii modular glass
    }

    function platterBorderColor() {
        if (dockWindow.isHyprland) return Qt.rgba(1.0, 1.0, 1.0, 0.29);
        if (dockWindow.isPython) return Qt.rgba(1.0, 1.0, 1.0, 0.14);
        return Qt.rgba(1.0, 1.0, 1.0, 0.22); // ii modular border
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // DOCK HOST CONTAINER (Houses Row and Mouse Tracker)
    // ─────────────────────────────────────────────────────────────────────────────
    Item {
        id: dockHostContainer
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: isBottom ? parent.bottom : undefined
        anchors.top: isTop ? parent.top : undefined
        anchors.bottomMargin: Settings.dockFloating ? Settings.dockEdgeGap : 0
        anchors.topMargin: Settings.dockFloating ? Settings.dockEdgeGap : 0
        width: dockHostRow.implicitWidth
        height: dockHostRow.implicitHeight
        z: 2

        // Slide down transition for autohide
        transform: Translate {
            id: autohideTranslate
            y: (!dockWindow.isRevealed && dockWindow.autohideActive) ? (dockHostContainer.height + Settings.dockEdgeGap + 20) : 0
            Behavior on y {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
        }

        // Global Dock Mouse Tracker for Magnification & Previews
        MouseArea {
            id: dockMouseArea
            anchors.fill: parent
            anchors.margins: -18
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            z: 0

            onPositionChanged: {
                if (Settings.dockEnablePreviews && !contextMenu.visible) {
                    var found = null;
                    for (var i = 0; i < DockService.dockItems.length; i++) {
                        var it = DockService.dockItems[i];
                        if (it.isSeparator || !it.isRunning) continue;
                        var itemCenterInPlatter = appsRow.x + (i * (dockWindow.baseItemSize + 8)) + dockWindow.baseItemSize / 2;
                        var dist = Math.abs(dockMouseArea.mouseX - itemCenterInPlatter);
                        if (dist < (dockWindow.baseItemSize * 0.55)) {
                            found = it;
                            break;
                        }
                    }
                    dockWindow.previewItem = found;
                } else {
                    dockWindow.previewItem = null;
                }
            }

            onExited: {
                dockWindow.previewItem = null;
            }
        }

        // ─────────────────────────────────────────────────────────────────────────
        // DOCK ISLANDS ROW
        // ─────────────────────────────────────────────────────────────────────────
        Row {
            id: dockHostRow
            anchors.centerIn: parent
            spacing: dockWindow.isIslands ? 12 : 0

            // ═════════════════════════════════════════════════════════════════════
            // ISLAND 1 / UNIFIED PLATTER (Applications Island)
            // ═════════════════════════════════════════════════════════════════════
            Rectangle {
                id: appsIsland
                height: dockWindow.baseItemSize + 14
                width: appsRow.implicitWidth + 36
                radius: dockWindow.platterRadius()
                color: dockWindow.platterBgColor()
                border.width: 1
                border.color: dockWindow.platterBorderColor()

                // Frost gradient highlight
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1.0, 1.0, 1.0, dockWindow.isHyprland ? 0.10 : 0.06) }
                        GradientStop { position: 0.5; color: Qt.rgba(1.0, 1.0, 1.0, dockWindow.isHyprland ? 0.05 : 0.02) }
                        GradientStop { position: 1.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.01) }
                    }
                }

                // Drop shadow
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: parent.radius + 4
                    color: Qt.rgba(0, 0, 0, 0.28)
                    z: -1
                }

                // Content Row inside Platter
                Row {
                    id: appsRow
                    anchors.centerIn: parent
                    spacing: 8

                    // 1. App Icons
                    Repeater {
                        model: DockService.dockItems

                        delegate: Item {
                            id: dockItemDelegate
                            required property var modelData
                            required property int index

                            readonly property bool isSeparator: modelData.isSeparator === true

                            width: isSeparator ? 9 : dockWindow.baseItemSize
                            height: dockWindow.baseItemSize + 10

                            // Separator between pinned and running
                            Rectangle {
                                visible: dockItemDelegate.isSeparator
                                anchors.centerIn: parent
                                width: 1
                                height: Math.round(dockWindow.baseItemSize * 0.55)
                                radius: 0.5
                                color: Qt.rgba(1.0, 1.0, 1.0, 0.25)
                            }

                            // Interactive App Icon Button
                            Item {
                                id: appButton
                                visible: !dockItemDelegate.isSeparator
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 4
                                width: dockWindow.baseItemSize
                                height: dockWindow.baseItemSize
                                transformOrigin: Item.Bottom

                                property bool isPressed: false
                                property real lensScale: 1.0

                                // Continuous magnification math
                                scale: {
                                    if (isPressed) return 0.90;
                                    if (!Settings.dockMagnify || !dockMouseArea.containsMouse) return 1.0;

                                    var itemCenterInPlatter = appsRow.x + dockItemDelegate.x + dockItemDelegate.width / 2;
                                    var dist = Math.abs(dockMouseArea.mouseX - itemCenterInPlatter);
                                    var reach = Settings.dockCascadeScale ? (dockWindow.baseItemSize * 2.3) : (dockWindow.baseItemSize * 0.95);

                                    if (dist < reach) {
                                        var factor = 0.5 * (1.0 + Math.cos(Math.PI * dist / reach));
                                        return 1.0 + (dockWindow.maxScale - 1.0) * factor;
                                    }
                                    return 1.0;
                                }

                                Behavior on scale {
                                    NumberAnimation { duration: 80; easing.type: Easing.OutQuad }
                                }

                                // Hover Capsule Highlight
                                Rectangle {
                                    id: btnHoverBg
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    radius: 14
                                    color: Qt.rgba(1.0, 1.0, 1.0, 0.24)
                                    opacity: (appBtnMouseArea.containsMouse || appButton.isPressed) ? 1.0 : 0.0
                                    Behavior on opacity {
                                        NumberAnimation { duration: 150 }
                                    }
                                }

                                // App Icon Image
                                Image {
                                    id: appIconImg
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    source: modelData.icon || ""
                                    smooth: true
                                    mipmap: true
                                    fillMode: Image.PreserveAspectFit
                                    visible: source !== "" && status === Image.Ready
                                }

                                // Fallback Symbol Icon if Image cannot load
                                Text {
                                    anchors.centerIn: parent
                                    visible: !appIconImg.visible
                                    text: Icons.glyph("apple.terminal")
                                    font.family: Typography.iconFamily
                                    font.pixelSize: Math.round(dockWindow.baseItemSize * 0.55)
                                    color: "#ffffff"
                                }

                                // Click & Right-click Interactions
                                MouseArea {
                                    id: appBtnMouseArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                                    onPressed: (mouse) => {
                                        if (mouse.button === Qt.LeftButton) {
                                            appButton.isPressed = true;
                                        }
                                    }

                                    onReleased: (mouse) => {
                                        appButton.isPressed = false;
                                        if (mouse.button === Qt.LeftButton) {
                                            DockService.activateItem(modelData);
                                        } else if (mouse.button === Qt.RightButton) {
                                            dockWindow.contextMenuItem = modelData;
                                            var pt = dockWindow.mapFromItem(appButton, appButton.width / 2, -10);
                                            contextMenu.x = pt.x - contextMenu.width / 2;
                                            contextMenu.y = pt.y - contextMenu.height - 12;
                                            contextMenu.visible = true;
                                        }
                                    }

                                    onCanceled: {
                                        appButton.isPressed = false;
                                    }
                                }
                            }

                            // Running Indicators
                            Item {
                                id: indicator
                                visible: !dockItemDelegate.isSeparator && Settings.dockShowRunningIndicators && modelData.isRunning
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 0
                                width: 16
                                height: 4

                                // Active / Focused Window Pill
                                Rectangle {
                                    id: focusedPill
                                    visible: modelData.isFocused
                                    anchors.centerIn: parent
                                    width: 14
                                    height: 3.5
                                    radius: 2
                                    color: Atoll.accentColor || "#0a84ff"

                                    Behavior on width {
                                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                    }
                                }

                                // Background Running Dot
                                Rectangle {
                                    id: runningDot
                                    visible: !modelData.isFocused
                                    anchors.centerIn: parent
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: Qt.rgba(1.0, 1.0, 1.0, 0.75)
                                }
                            }
                        }
                    }

                    // 2. Inline Section (Visible when NOT in Islands Mode)
                    // Divider
                    Rectangle {
                        visible: !dockWindow.isIslands && (Boolean(Settings.dockEnableMedia && MPRISService.hasMedia) || Settings.dockEnableWeather || Settings.dockEnableClock || Settings.dockEnableBattery || Settings.dockEnableTasks || Settings.dockEnablePhone || Settings.dockEnableSports || Settings.dockEnableUtilities || Settings.dockShowLauncher || Settings.dockShowTrash)
                        width: 1
                        height: Math.round(dockWindow.baseItemSize * 0.55)
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.22)
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    // Inline Media Widget
                    Item {
                        id: inlineMediaContainer
                        visible: !dockWindow.isIslands && Boolean(Settings.dockEnableMedia) && Boolean(MPRISService.hasMedia)
                        width: mediaContentRow.implicitWidth
                        height: dockWindow.baseItemSize

                        RowLayout {
                            id: mediaContentRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Rectangle {
                                width: 32
                                height: 32
                                radius: 8
                                color: Qt.rgba(1, 1, 1, 0.12)
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    source: MPRISService.artUrl || ""
                                    fillMode: Image.PreserveAspectCrop
                                    visible: source !== "" && status === Image.Ready
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !MPRISService.artUrl
                                    text: Icons.glyph("music.note")
                                    font.family: Typography.iconFamily
                                    font.pixelSize: 16
                                    color: "#ffffff"
                                }
                            }

                            Column {
                                Layout.preferredWidth: 95
                                spacing: 1

                                Text {
                                    text: MPRISService.trackTitle || "No Media"
                                    color: "#ffffff"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    width: parent.width
                                }

                                Text {
                                    text: MPRISService.trackArtist || "Unknown"
                                    color: Qt.rgba(1, 1, 1, 0.65)
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                    width: parent.width
                                }
                            }

                            Rectangle {
                                width: 26
                                height: 26
                                radius: 13
                                color: playBtnMouseArea.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.10)

                                Text {
                                    anchors.centerIn: parent
                                    text: MPRISService.isPlaying ? Icons.glyph("pause.fill") || "pause" : Icons.glyph("play.fill") || "play_arrow"
                                    font.family: Typography.iconFamily
                                    font.pixelSize: 14
                                    color: "#ffffff"
                                }

                                MouseArea {
                                    id: playBtnMouseArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        if (MPRISService.activePlayer) MPRISService.activePlayer.playPause();
                                    }
                                }
                            }
                        }
                    }

                                        // Inline Sports Widget (ii Dock Sports)
                    Rectangle {
                        id: inlineSportsWidget
                        visible: !dockWindow.isIslands && Settings.dockEnableSports && Boolean(SportsService.currentGame)
                        height: dockWindow.baseItemSize - 8
                        width: inlineSportsRow.implicitWidth + 14
                        radius: 12
                        color: inlineSportsArea.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.12)
                        anchors.verticalCenter: parent.verticalCenter

                        RowLayout {
                            id: inlineSportsRow
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                width: 26
                                height: 18
                                radius: 4
                                color: Qt.rgba(1, 1, 1, 0.16)
                                Text {
                                    anchors.centerIn: parent
                                    text: SportsService.currentGame ? SportsService.currentGame.league : "EPL"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: "#ffffff"
                                }
                            }

                            Text {
                                text: SportsService.currentGame ? (SportsService.currentGame.team1 + " " + SportsService.currentGame.score1 + " - " + SportsService.currentGame.score2 + " " + SportsService.currentGame.team2) : ""
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: "#ffffff"
                            }

                            Rectangle {
                                width: inlineStatusText.implicitWidth + 8
                                height: 16
                                radius: 8
                                color: (SportsService.currentGame && SportsService.currentGame.isLive) ? "#2b8a3e" : Qt.rgba(1, 1, 1, 0.14)
                                Text {
                                    id: inlineStatusText
                                    anchors.centerIn: parent
                                    text: SportsService.currentGame ? SportsService.currentGame.status : ""
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: "#ffffff"
                                }
                            }
                        }

                        MouseArea {
                            id: inlineSportsArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: SportsService.nextGame()
                        }
                    }

                    // Inline Quick Tools / Utilities Widget (ii Dock Utilities)
                    Rectangle {
                        id: inlineUtilitiesWidget
                        visible: !dockWindow.isIslands && Settings.dockEnableUtilities
                        height: dockWindow.baseItemSize - 8
                        width: inlineUtilsRow.implicitWidth + 12
                        radius: 12
                        color: Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.12)
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: inlineUtilsRow
                            anchors.centerIn: parent
                            spacing: 4

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: inlineClipMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: Icons.glyph("doc.on.clipboard")
                                    font.family: Typography.iconFamily
                                    font.pixelSize: 13
                                    color: "#ffffff"
                                }
                                MouseArea {
                                    id: inlineClipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: Quickshell.execDetached(["atoll", "settings", "clipboard"])
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: inlinePickMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: Icons.glyph("eyedropper")
                                    font.family: Typography.iconFamily
                                    font.pixelSize: 13
                                    color: "#ffffff"
                                }
                                MouseArea {
                                    id: inlinePickMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: Quickshell.execDetached(["python3", Quickshell.shellPath("bin/atoll-pick-sample.py")])
                                }
                            }

                            Rectangle {
                                width: inlineCpuText.implicitWidth + 8
                                height: 20
                                radius: 6
                                color: Qt.rgba(1, 1, 1, 0.12)
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    id: inlineCpuText
                                    anchors.centerIn: parent
                                    text: Math.round(sysmon.cpuUsage || 0) + "%"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: (sysmon.cpuUsage > 80) ? "#ff6b6b" : "#ffffff"
                                }
                            }
                        }
                    }

                    // Inline Weather Widget (ii 3D Weather Icon + Temperature)
                    Rectangle {
                        visible: !dockWindow.isIslands && Settings.dockEnableWeather
                        width: weatherRow.implicitWidth + 14
                        height: 28
                        radius: 14
                        color: weatherMouseArea.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.08)
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: weatherRow
                            anchors.centerIn: parent
                            spacing: 5

                            Image {
                                source: WeatherService.iconPath
                                width: 18
                                height: 18
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: WeatherService.temperature
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: "#ffffff"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: weatherMouseArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: WeatherService.refresh()
                        }
                    }

                    // Inline Digital Clock Widget (ii ClockTile)
                    Rectangle {
                        visible: !dockWindow.isIslands && Settings.dockEnableClock
                        width: clockRow.implicitWidth + 14
                        height: 28
                        radius: 14
                        color: inlineClockArea.containsMouse ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(1, 1, 1, 0.08)
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: clockRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: Qt.formatDateTime(dockWindow.currentTime, "hh:mm")
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                font.family: Typography.familyMono
                                color: "#ffffff"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: inlineClockArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: Quickshell.execDetached(["atoll", "settings"])
                        }
                    }

                    // Inline Battery Widget (ii BatteryTile)
                    Rectangle {
                        visible: !dockWindow.isIslands && Settings.dockEnableBattery
                        width: batteryRow.implicitWidth + 14
                        height: 28
                        radius: 14
                        color: inlineBatteryArea.containsMouse ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(1, 1, 1, 0.08)
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: batteryRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: sysmon.isCharging ? "⚡" : "🔋"
                                font.pixelSize: 11
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: String(sysmon.batteryPercent) + "%"
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: "#ffffff"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: inlineBatteryArea
                            anchors.fill: parent
                            hoverEnabled: true
                        }
                    }

                    // Inline Tasks / To-Do Widget (ii DockTasksWidget)
                    Item {
                        visible: !dockWindow.isIslands && Settings.dockEnableTasks
                        width: dockWindow.baseItemSize
                        height: dockWindow.baseItemSize

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 14
                            color: inlineTasksArea.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.10)

                            Text {
                                anchors.centerIn: parent
                                text: Icons.glyph("checklist") || "checklist"
                                font.family: Typography.iconFamily
                                font.pixelSize: Math.round(dockWindow.baseItemSize * 0.45)
                                color: "#ffffff"
                            }
                        }

                        MouseArea {
                            id: inlineTasksArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: Quickshell.execDetached(["atoll", "settings"])
                        }
                    }

                    // Inline Phone Widget (ii DockPhoneWidget with 3D Phone Icon)
                    Item {
                        visible: !dockWindow.isIslands && Settings.dockEnablePhone
                        width: dockWindow.baseItemSize
                        height: dockWindow.baseItemSize

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 14
                            color: inlinePhoneArea.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.08)

                            Image {
                                anchors.centerIn: parent
                                width: Math.round(dockWindow.baseItemSize * 0.55)
                                height: Math.round(dockWindow.baseItemSize * 0.55)
                                source: "file://" + Quickshell.shellPath("assets/ii/icons/phone/phone-generic-android.png")
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }
                        }

                        MouseArea {
                            id: inlinePhoneArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: Quickshell.execDetached(["kdeconnect-app"])
                        }
                    }

                    // Inline Launcher Button
                    Item {
                        visible: !dockWindow.isIslands && Settings.dockShowLauncher
                        width: dockWindow.baseItemSize
                        height: dockWindow.baseItemSize

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 14
                            color: inlineLauncherArea.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.12)

                            Text {
                                anchors.centerIn: parent
                                text: Icons.glyph("square.grid.2x2")
                                font.family: Typography.iconFamily
                                font.pixelSize: Math.round(dockWindow.baseItemSize * 0.45)
                                color: "#ffffff"
                            }
                        }

                        MouseArea {
                            id: inlineLauncherArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: Quickshell.execDetached(["atoll", "settings"])
                        }
                    }

                    // Inline Real macOS Glass Trash Can (ii Dock Full Style)
                    Item {
                        id: inlineTrashItem
                        visible: !dockWindow.isIslands && Settings.dockShowTrash
                        width: dockWindow.baseItemSize
                        height: dockWindow.baseItemSize
                        anchors.bottom: parent.bottom
                        transformOrigin: Item.Bottom

                        // Hover Magnification scale
                        scale: {
                            if (!Settings.dockMagnify || !dockMouseArea.containsMouse) return 1.0;
                            var itemCenter = appsRow.x + inlineTrashItem.x + inlineTrashItem.width / 2;
                            var dist = Math.abs(dockMouseArea.mouseX - itemCenter);
                            var reach = Settings.dockCascadeScale ? (dockWindow.baseItemSize * 2.3) : (dockWindow.baseItemSize * 0.95);
                            if (dist < reach) {
                                var factor = 0.5 * (1.0 + Math.cos(Math.PI * dist / reach));
                                return 1.0 + (dockWindow.maxScale - 1.0) * factor;
                            }
                            return 1.0;
                        }

                        Behavior on scale {
                            NumberAnimation { duration: 80; easing.type: Easing.OutQuad }
                        }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            color: inlineTrashArea.containsMouse ? Qt.rgba(1, 1, 1, 0.24) : "transparent"

                            Image {
                                anchors.centerIn: parent
                                width: Math.round(dockWindow.baseItemSize * 0.92)
                                height: Math.round(dockWindow.baseItemSize * 0.92)
                                source: TrashService.iconPath
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }

                            // macOS Item Count Badge
                            Rectangle {
                                visible: TrashService.count > 0
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: -1
                                anchors.rightMargin: -1
                                width: Math.max(16, inlineTrashBadgeText.implicitWidth + 8)
                                height: 16
                                radius: 8
                                color: "#e03131"
                                border.width: 1.5
                                border.color: "#ffffff"

                                Text {
                                    id: inlineTrashBadgeText
                                    anchors.centerIn: parent
                                    text: TrashService.count > 99 ? "99+" : String(TrashService.count)
                                    color: "#ffffff"
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }
                        }

                        MouseArea {
                            id: inlineTrashArea
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    trashContextMenu.showMenu(inlineTrashItem);
                                } else {
                                    TrashService.openTrash();
                                }
                            }
                        }
                    }
                }
            }

            // ═════════════════════════════════════════════════════════════════════
            // ISLAND 2: DEDICATED EMBEDDED MEDIA ISLAND (ii Dock Style)
            // ═════════════════════════════════════════════════════════════════════
            Rectangle {
                id: mediaWidget
                visible: dockWindow.isIslands && Boolean(Settings.dockEnableMedia) && Boolean(MPRISService.hasMedia)
                height: dockWindow.baseItemSize + 14
                width: isolatedMediaRow.implicitWidth + 24
                radius: dockWindow.platterRadius()
                color: dockWindow.platterBgColor()
                border.width: 1
                border.color: dockWindow.platterBorderColor()

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.08) }
                        GradientStop { position: 1.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.01) }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: parent.radius + 4
                    color: Qt.rgba(0, 0, 0, 0.28)
                    z: -1
                }

                RowLayout {
                    id: isolatedMediaRow
                    anchors.centerIn: parent
                    spacing: 8

                    Rectangle {
                        width: dockWindow.baseItemSize - 12
                        height: dockWindow.baseItemSize - 12
                        radius: 10
                        color: Qt.rgba(1, 1, 1, 0.12)
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: MPRISService.artUrl || ""
                            fillMode: Image.PreserveAspectCrop
                            visible: source !== "" && status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !MPRISService.artUrl
                            text: Icons.glyph("music.note")
                            font.family: Typography.iconFamily
                            font.pixelSize: 16
                            color: "#ffffff"
                        }
                    }

                    Column {
                        Layout.preferredWidth: 100
                        spacing: 1

                        Text {
                            text: MPRISService.trackTitle || "No Media"
                            color: "#ffffff"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            width: parent.width
                        }

                        Text {
                            text: MPRISService.trackArtist || "Unknown Artist"
                            color: Qt.rgba(1, 1, 1, 0.65)
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        color: isolatedPlayArea.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.10)

                        Text {
                            anchors.centerIn: parent
                            text: MPRISService.isPlaying ? Icons.glyph("pause.fill") || "pause" : Icons.glyph("play.fill") || "play_arrow"
                            font.family: Typography.iconFamily
                            font.pixelSize: 15
                            color: "#ffffff"
                        }

                        MouseArea {
                            id: isolatedPlayArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (MPRISService.activePlayer) MPRISService.activePlayer.playPause();
                            }
                        }
                    }

                    Rectangle {
                        width: 24
                        height: 24
                        radius: 12
                        color: isolatedNextArea.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.08)

                        Text {
                            anchors.centerIn: parent
                            text: Icons.glyph("forward.fill") || "skip_next"
                            font.family: Typography.iconFamily
                            font.pixelSize: 13
                            color: "#ffffff"
                        }

                        MouseArea {
                            id: isolatedNextArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (MPRISService.activePlayer) MPRISService.activePlayer.next();
                            }
                        }
                    }
                }
            }

            // ═════════════════════════════════════════════════════════════════════
            // ISLAND 3: UTILITIES & CLOCK & WEATHER ISLAND (ii Dock Style)
            // ═════════════════════════════════════════════════════════════════════
            Rectangle {
                id: utilitiesIsland
                visible: dockWindow.isIslands && (Settings.dockEnableWeather || Settings.dockEnableClock || Settings.dockEnableBattery || Settings.dockEnableTasks || Settings.dockEnablePhone || Settings.dockEnableSports || Settings.dockEnableUtilities || Settings.dockShowLauncher || Settings.dockShowTrash)
                height: dockWindow.baseItemSize + 14
                width: utilitiesRow.implicitWidth + 24
                radius: dockWindow.platterRadius()
                color: dockWindow.platterBgColor()
                border.width: 1
                border.color: dockWindow.platterBorderColor()

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.08) }
                        GradientStop { position: 1.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.01) }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: parent.radius + 4
                    color: Qt.rgba(0, 0, 0, 0.28)
                    z: -1
                }

                Row {
                    id: utilitiesRow
                    anchors.centerIn: parent
                    spacing: 8

                                        // Sports Scoreboard Widget (ii Dock Sports)
                    Rectangle {
                        id: islandSportsWidget
                        visible: Settings.dockEnableSports && Boolean(SportsService.currentGame)
                        height: dockWindow.baseItemSize - 8
                        width: islandSportsRow.implicitWidth + 14
                        radius: 12
                        color: islandSportsArea.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.12)
                        anchors.verticalCenter: parent.verticalCenter

                        RowLayout {
                            id: islandSportsRow
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                width: 26
                                height: 18
                                radius: 4
                                color: Qt.rgba(1, 1, 1, 0.16)
                                Text {
                                    anchors.centerIn: parent
                                    text: SportsService.currentGame ? SportsService.currentGame.league : "EPL"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: "#ffffff"
                                }
                            }

                            Text {
                                text: SportsService.currentGame ? (SportsService.currentGame.team1 + " " + SportsService.currentGame.score1 + " - " + SportsService.currentGame.score2 + " " + SportsService.currentGame.team2) : ""
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: "#ffffff"
                            }

                            Rectangle {
                                width: islandStatusText.implicitWidth + 8
                                height: 16
                                radius: 8
                                color: (SportsService.currentGame && SportsService.currentGame.isLive) ? "#2b8a3e" : Qt.rgba(1, 1, 1, 0.14)
                                Text {
                                    id: islandStatusText
                                    anchors.centerIn: parent
                                    text: SportsService.currentGame ? SportsService.currentGame.status : ""
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: "#ffffff"
                                }
                            }
                        }

                        MouseArea {
                            id: islandSportsArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: SportsService.nextGame()
                        }
                    }

                    // Quick Tools / Utilities Widget (ii Dock Utilities)
                    Rectangle {
                        id: islandUtilitiesWidget
                        visible: Settings.dockEnableUtilities
                        height: dockWindow.baseItemSize - 8
                        width: islandUtilsRow.implicitWidth + 12
                        radius: 12
                        color: Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.12)
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: islandUtilsRow
                            anchors.centerIn: parent
                            spacing: 4

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: islandClipMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: Icons.glyph("doc.on.clipboard")
                                    font.family: Typography.iconFamily
                                    font.pixelSize: 13
                                    color: "#ffffff"
                                }
                                MouseArea {
                                    id: islandClipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: Quickshell.execDetached(["atoll", "settings", "clipboard"])
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: islandPickMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: Icons.glyph("eyedropper")
                                    font.family: Typography.iconFamily
                                    font.pixelSize: 13
                                    color: "#ffffff"
                                }
                                MouseArea {
                                    id: islandPickMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: Quickshell.execDetached(["python3", Quickshell.shellPath("bin/atoll-pick-sample.py")])
                                }
                            }

                            Rectangle {
                                width: islandCpuText.implicitWidth + 8
                                height: 20
                                radius: 6
                                color: Qt.rgba(1, 1, 1, 0.12)
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    id: islandCpuText
                                    anchors.centerIn: parent
                                    text: Math.round(sysmon.cpuUsage || 0) + "%"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: (sysmon.cpuUsage > 80) ? "#ff6b6b" : "#ffffff"
                                }
                            }
                        }
                    }

                    // 3D Weather Widget (ii Assets sun.png etc.)
                    Rectangle {
                        id: weatherWidget
                        visible: Settings.dockEnableWeather
                        width: weatherCol.implicitWidth + 16
                        height: dockWindow.baseItemSize - 8
                        radius: 14
                        color: isolatedWeatherArea.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.08)
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: weatherCol
                            anchors.centerIn: parent
                            spacing: 5

                            Image {
                                source: WeatherService.iconPath
                                width: 18
                                height: 18
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: WeatherService.temperature
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: "#ffffff"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: isolatedWeatherArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: WeatherService.refresh()
                        }
                    }

                    // Digital Clock Widget (ii ClockTile)
                    Rectangle {
                        visible: Settings.dockEnableClock
                        width: isolatedClockCol.implicitWidth + 14
                        height: dockWindow.baseItemSize - 8
                        radius: 14
                        color: isolatedClockArea.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.08)
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: isolatedClockCol
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: Qt.formatDateTime(dockWindow.currentTime, "hh:mm")
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                font.family: Typography.familyMono
                                color: "#ffffff"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: isolatedClockArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: Quickshell.execDetached(["atoll", "settings"])
                        }
                    }

                    // Battery Pill (ii BatteryTile)
                    Rectangle {
                        visible: Settings.dockEnableBattery
                        width: isolatedBatteryCol.implicitWidth + 14
                        height: dockWindow.baseItemSize - 8
                        radius: 14
                        color: isolatedBatteryArea.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.08)
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: isolatedBatteryCol
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: sysmon.isCharging ? "⚡" : "🔋"
                                font.pixelSize: 11
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: String(sysmon.batteryPercent) + "%"
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: "#ffffff"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: isolatedBatteryArea
                            anchors.fill: parent
                            hoverEnabled: true
                        }
                    }

                    // Tasks Checklist Button (ii DockTasksWidget)
                    Item {
                        visible: Settings.dockEnableTasks
                        width: dockWindow.baseItemSize
                        height: dockWindow.baseItemSize

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 14
                            color: isolatedTasksArea.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.10)

                            Text {
                                anchors.centerIn: parent
                                text: Icons.glyph("checklist") || "checklist"
                                font.family: Typography.iconFamily
                                font.pixelSize: Math.round(dockWindow.baseItemSize * 0.45)
                                color: "#ffffff"
                            }
                        }

                        MouseArea {
                            id: isolatedTasksArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: Quickshell.execDetached(["atoll", "settings"])
                        }
                    }

                    // Launcher Grid Button
                    Item {
                        visible: Settings.dockShowLauncher
                        width: dockWindow.baseItemSize
                        height: dockWindow.baseItemSize

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 14
                            color: isolatedLauncherArea.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.12)

                            Text {
                                anchors.centerIn: parent
                                text: Icons.glyph("square.grid.2x2")
                                font.family: Typography.iconFamily
                                font.pixelSize: Math.round(dockWindow.baseItemSize * 0.45)
                                color: "#ffffff"
                            }
                        }

                        MouseArea {
                            id: isolatedLauncherArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: Quickshell.execDetached(["atoll", "settings"])
                        }
                    }

                    // Real macOS Glass Trash Can (ii Dock Full Style)
                    Item {
                        id: isolatedTrashItem
                        visible: Settings.dockShowTrash
                        width: dockWindow.baseItemSize
                        height: dockWindow.baseItemSize
                        anchors.bottom: parent.bottom
                        transformOrigin: Item.Bottom

                        // Hover Magnification scale
                        scale: {
                            if (!Settings.dockMagnify || !dockMouseArea.containsMouse) return 1.0;
                            var itemCenter = utilitiesRow.x + isolatedTrashItem.x + isolatedTrashItem.width / 2;
                            var dist = Math.abs(dockMouseArea.mouseX - (utilitiesIsland.x + itemCenter));
                            var reach = Settings.dockCascadeScale ? (dockWindow.baseItemSize * 2.3) : (dockWindow.baseItemSize * 0.95);
                            if (dist < reach) {
                                var factor = 0.5 * (1.0 + Math.cos(Math.PI * dist / reach));
                                return 1.0 + (dockWindow.maxScale - 1.0) * factor;
                            }
                            return 1.0;
                        }

                        Behavior on scale {
                            NumberAnimation { duration: 80; easing.type: Easing.OutQuad }
                        }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            color: isolatedTrashArea.containsMouse ? Qt.rgba(1, 1, 1, 0.24) : "transparent"

                            Image {
                                anchors.centerIn: parent
                                width: Math.round(dockWindow.baseItemSize * 0.92)
                                height: Math.round(dockWindow.baseItemSize * 0.92)
                                source: TrashService.iconPath
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }

                            // macOS Item Count Badge
                            Rectangle {
                                visible: TrashService.count > 0
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: -1
                                anchors.rightMargin: -1
                                width: Math.max(16, isolatedTrashBadgeText.implicitWidth + 8)
                                height: 16
                                radius: 8
                                color: "#e03131"
                                border.width: 1.5
                                border.color: "#ffffff"

                                Text {
                                    id: isolatedTrashBadgeText
                                    anchors.centerIn: parent
                                    text: TrashService.count > 99 ? "99+" : String(TrashService.count)
                                    color: "#ffffff"
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }
                        }

                        MouseArea {
                            id: isolatedTrashArea
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    trashContextMenu.showMenu(isolatedTrashItem);
                                } else {
                                    TrashService.openTrash();
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // LIVE WINDOW PREVIEW CARD (ii Dock Style Live Previews)
    // ─────────────────────────────────────────────────────────────────────────────
    Rectangle {
        id: livePreviewCard
        visible: Settings.dockEnablePreviews && dockWindow.previewItem !== null && !contextMenu.visible
        z: 95
        width: 170
        height: previewCol.implicitHeight + 18
        radius: 14
        color: Qt.rgba(0.09, 0.11, 0.17, 0.94)
        border.width: 1
        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.35)

        x: Math.round(dockHostContainer.x + dockMouseArea.mouseX - width / 2)
        y: Math.round(dockHostContainer.y - height - 12)

        Behavior on opacity {
            NumberAnimation { duration: 120 }
        }

        Column {
            id: previewCol
            anchors.centerIn: parent
            width: parent.width - 16
            spacing: 6

            RowLayout {
                width: parent.width
                spacing: 6

                Image {
                    source: dockWindow.previewItem ? dockWindow.previewItem.icon : ""
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    fillMode: Image.PreserveAspectFit
                }

                Text {
                    text: dockWindow.previewItem ? dockWindow.previewItem.name : ""
                    color: "#ffffff"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                Rectangle {
                    visible: dockWindow.previewItem && dockWindow.previewItem.windowCount > 1
                    width: 16
                    height: 16
                    radius: 8
                    color: Atoll.accentColor || "#0a84ff"

                    Text {
                        anchors.centerIn: parent
                        text: dockWindow.previewItem ? String(dockWindow.previewItem.windowCount) : "1"
                        color: "#ffffff"
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 70
                radius: 8
                color: Qt.rgba(0.05, 0.06, 0.09, 0.85)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.15)
                clip: true

                Rectangle {
                    anchors.top: parent.top
                    width: parent.width
                    height: 14
                    color: Qt.rgba(1, 1, 1, 0.08)

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        Rectangle { width: 5; height: 5; radius: 2.5; color: "#ff5f56" }
                        Rectangle { width: 5; height: 5; radius: 2.5; color: "#ffbd2e" }
                        Rectangle { width: 5; height: 5; radius: 2.5; color: "#27c93f" }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 6
                    width: parent.width - 16
                    text: {
                        if (!dockWindow.previewItem || !dockWindow.previewItem.toplevels || dockWindow.previewItem.toplevels.length === 0)
                            return dockWindow.previewItem ? dockWindow.previewItem.name : "";
                        return dockWindow.previewItem.toplevels[0].title || dockWindow.previewItem.name;
                    }
                    color: Qt.rgba(1, 1, 1, 0.85)
                    font.pixelSize: 10
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                    wrapMode: Text.WrapAnywhere
                    maximumLineCount: 2
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (dockWindow.previewItem) {
                            DockService.activateItem(dockWindow.previewItem);
                            dockWindow.previewItem = null;
                        }
                    }
                }
            }
        }
    }

    // Dismiss overlay for Context Menu
    MouseArea {
        id: menuDismiss
        visible: contextMenu.visible
        anchors.fill: parent
        z: 98
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: {
            contextMenu.visible = false;
        }
    }

    // Context Menu
    Rectangle {
        id: contextMenu
        visible: false
        z: 100
        width: 184
        height: menuCol.implicitHeight + 16
        radius: 18
        color: Qt.rgba(0.09, 0.10, 0.16, 0.90)
        border.width: 1
        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.38)

        Column {
            id: menuCol
            anchors.centerIn: parent
            width: parent.width - 16
            spacing: 4

            Text {
                text: dockWindow.contextMenuItem ? dockWindow.contextMenuItem.name : ""
                color: Qt.rgba(1.0, 1.0, 1.0, 0.65)
                font.pixelSize: 11
                font.weight: Font.Bold
                elide: Text.ElideRight
                width: parent.width
                leftPadding: 8
                topPadding: 4
                bottomPadding: 2
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(1.0, 1.0, 1.0, 0.12)
            }

            Rectangle {
                width: parent.width
                height: 28
                radius: 6
                color: actionNewWindowArea.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8

                    Text {
                        text: "New Window"
                        color: "#ffffff"
                        font.pixelSize: 12
                    }
                }

                MouseArea {
                    id: actionNewWindowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (dockWindow.contextMenuItem) {
                            DockService.launch(dockWindow.contextMenuItem.appId);
                        }
                        contextMenu.visible = false;
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 28
                radius: 6
                color: actionPinArea.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8

                    Text {
                        text: (dockWindow.contextMenuItem && dockWindow.contextMenuItem.isPinned) ? "Unpin from Dock" : "Keep in Dock"
                        color: "#ffffff"
                        font.pixelSize: 12
                    }
                }

                MouseArea {
                    id: actionPinArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (dockWindow.contextMenuItem) {
                            DockService.togglePin(dockWindow.contextMenuItem.appId);
                        }
                        contextMenu.visible = false;
                    }
                }
            }

            Rectangle {
                visible: dockWindow.contextMenuItem && dockWindow.contextMenuItem.isRunning
                width: parent.width
                height: 28
                radius: 6
                color: actionCloseArea.containsMouse ? Qt.rgba(1.0, 0.25, 0.25, 0.25) : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8

                    Text {
                        text: "Quit"
                        color: actionCloseArea.containsMouse ? "#ff453a" : "#ffffff"
                        font.pixelSize: 12
                    }
                }

                MouseArea {
                    id: actionCloseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (dockWindow.contextMenuItem) {
                            DockService.closeItem(dockWindow.contextMenuItem);
                        }
                        contextMenu.visible = false;
                    }
                }
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // TRASH CONTEXT MENU (ii Dock Style)
    // ─────────────────────────────────────────────────────────────────────────────
    Rectangle {
        id: trashContextMenu
        visible: false
        z: 99
        width: 160
        height: trashMenuCol.implicitHeight + 16
        radius: 12
        color: Qt.rgba(0.12, 0.14, 0.20, 0.96)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.18)

        property var anchorItem: null

        function showMenu(item) {
            anchorItem = item;
            var pos = item.mapToItem(dockHostContainer, 0, 0);
            x = Math.max(10, Math.min(dockWindow.width - width - 10, pos.x + (item.width - width) / 2));
            y = Math.max(10, pos.y - height - 8);
            visible = true;
        }

        function hideMenu() {
            visible = false;
            anchorItem = null;
        }

        Column {
            id: trashMenuCol
            anchors.centerIn: parent
            width: parent.width - 16
            spacing: 4

            // Header info
            RowLayout {
                width: parent.width
                spacing: 6
                Text {
                    text: Icons.glyph("trash")
                    font.family: Typography.iconFamily
                    font.pixelSize: 13
                    color: Qt.rgba(1, 1, 1, 0.65)
                }
                Text {
                    text: TrashService.count > 0 ? (TrashService.count + " items in Trash") : "Trash is Empty"
                    font.pixelSize: 11
                    font.bold: true
                    color: "#ffffff"
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(1, 1, 1, 0.12)
            }

            // Open Trash Option
            Rectangle {
                width: parent.width
                height: 28
                radius: 6
                color: openTrashMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 6
                    Text {
                        text: Icons.glyph("folder")
                        font.family: Typography.iconFamily
                        font.pixelSize: 12
                        color: "#ffffff"
                    }
                    Text {
                        text: "Open Trash"
                        font.pixelSize: 11
                        color: "#ffffff"
                    }
                }
                MouseArea {
                    id: openTrashMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        TrashService.openTrash();
                        trashContextMenu.hideMenu();
                    }
                }
            }

            // Empty Trash Option
            Rectangle {
                visible: TrashService.count > 0
                width: parent.width
                height: 28
                radius: 6
                color: emptyTrashMouse.containsMouse ? Qt.rgba(224, 49, 49, 0.25) : "transparent"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 6
                    Text {
                        text: Icons.glyph("trash.fill")
                        font.family: Typography.iconFamily
                        font.pixelSize: 12
                        color: "#ff6b6b"
                    }
                    Text {
                        text: "Empty Trash"
                        font.pixelSize: 11
                        font.bold: true
                        color: "#ff6b6b"
                    }
                }
                MouseArea {
                    id: emptyTrashMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        TrashService.emptyTrash();
                        trashContextMenu.hideMenu();
                    }
                }
            }
        }
    }

}
