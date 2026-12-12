pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Services.Mpris
import stage.modules.common.functions
import stage.modules.common.widgets
import stage.services
import stage.modules.common.models
import inir.services as InirServices
import QtQuick.Effects
import "../../../services" as AtollServices
import "./widgets"
import "./utilities" as Utilities
import "."

Item {
    id: root

    AtollServices.MPRISService {
        id: atollMpris
    }

    property bool isVertical: false
    property var dockContent: null
    property int delegateIndex: -1

    readonly property real buttonSize: (root.dockContent && root.dockContent.effectiveButtonSize) ? root.dockContent.effectiveButtonSize : Appearance.sizes.dockButtonSize
    readonly property real dotMargin: root.dockContent?.dotMargin ?? Math.max(1, Math.round((Config.options?.dock.height ?? 60) * 0.2) - 2)
    readonly property real dotMarginV: root.dockContent?.dotMarginV ?? root.dotMargin
    readonly property real slotSize: root.dockContent?.buttonSlotSize ?? (buttonSize + dotMargin * 2)
    readonly property real slotHeight: root.dockContent
        ? (root.isVertical ? root.dockContent.buttonSlotSize : root.dockContent.buttonSlotHeight)
        : (buttonSize + dotMarginV * 2)
    readonly property real fixedSlots: isVertical ? 2.5 : 5.6
    readonly property real fixedLength: fixedSlots * slotSize

    implicitWidth: root.isVertical ? root.slotSize : root.fixedLength
    implicitHeight: root.isVertical ? root.slotSize : root.slotHeight
    function toggleMediaControls() {
        if (mediaPanel.active && !mediaPanel.isClosing) {
            mediaPanel.close();
        } else {
            mediaPanel.open();
        }
    }

    Connections {
        target: mediaPanel
        function onActiveChanged() {
            if (GlobalStates.mediaControlsOpen !== mediaPanel.active)
                GlobalStates.mediaControlsOpen = mediaPanel.active;
        }
    }
    Connections {
        target: GlobalStates
        function onMediaControlsOpenChanged() {
            if (GlobalStates.mediaControlsOpen && !mediaPanel.active) {
                mediaPanel.open();
            } else if (!GlobalStates.mediaControlsOpen && mediaPanel.active && !mediaPanel.isClosing) {
                mediaPanel.close();
            }
        }
    }

    // Magnified with the icons, at the muted share the dock keeps for a widget
    // body: the delegate wrapper grows the slot by exactly the room this scale
    // needs, so the neighbours slide instead of being drawn over.
    readonly property real contentMagnification: root.dockContent ? root.dockContent._getSlotMagScale(root) : 1.0
    scale: root.contentMagnification
    transformOrigin: root.dockContent?.magnificationTransformOrigin ?? Item.Bottom

    readonly property real widgetRadius: 8

    // ── Media Player State ────────────────────────────────────────────────
    function togglePlaying() {
        if (root.currentPlayer && typeof root.currentPlayer.togglePlaying === "function") {
            root.currentPlayer.togglePlaying();
        } else if (atollMpris && typeof atollMpris.togglePlay === "function") {
            atollMpris.togglePlay();
        } else if (root.currentPlayer && typeof root.currentPlayer.playPause === "function") {
            root.currentPlayer.playPause();
        }
    }
    function nextTrack() {
        if (root.currentPlayer) {
            root.currentPlayer.next();
        } else if (typeof InirServices !== "undefined" && InirServices?.MprisController) {
            root.nextTrack();
        } else if (atollMpris && atollMpris.activePlayer) {
            atollMpris.activePlayer.next();
        }
    }
    function prevTrack() {
        if (root.currentPlayer) {
            root.currentPlayer.previous();
        } else if (typeof InirServices !== "undefined" && InirServices?.MprisController) {
            root.prevTrack();
        } else if (atollMpris && atollMpris.activePlayer) {
            atollMpris.activePlayer.previous();
        }
    }

    readonly property MprisPlayer currentPlayer: {
        if (typeof InirServices !== "undefined" && InirServices?.MprisController?.activePlayer)
            return InirServices.MprisController.activePlayer;
        if (atollMpris && atollMpris.activePlayer)
            return atollMpris.activePlayer;
        return (typeof Mpris !== "undefined" && Mpris.players.values.length > 0) ? Mpris.players.values[0] : null;
    }
    readonly property bool hasPlayer: !!currentPlayer
    readonly property bool isPlaying: currentPlayer?.isPlaying ?? false
    readonly property string title: {
        if (currentPlayer && currentPlayer.trackTitle && currentPlayer.trackTitle.length > 0)
            return StringUtils.cleanMusicTitle(currentPlayer.trackTitle);
        if (typeof InirServices !== "undefined" && InirServices?.MprisController) {
            var t = InirServices.MprisController.titleOf(root.currentPlayer);
            if (t && t.length > 0) return StringUtils.cleanMusicTitle(t);
        }
        return Translation.tr("No media");
    }
    readonly property string artist: {
        if (currentPlayer && currentPlayer.trackArtist && currentPlayer.trackArtist.length > 0)
            return currentPlayer.trackArtist;
        if (typeof InirServices !== "undefined" && InirServices?.MprisController) {
            var a = InirServices.MprisController.artistOf(root.currentPlayer);
            if (a && a.length > 0) return a;
        }
        return Translation.tr("Unknown Artist");
    }
    readonly property string artUrl: {
        if (atollMpris && atollMpris.persistentArtUrl && atollMpris.persistentArtUrl !== "")
            return atollMpris.persistentArtUrl;
        if (atollMpris && atollMpris.artUrl && atollMpris.artUrl !== "")
            return atollMpris.artUrl;
        if (currentPlayer && currentPlayer.trackArtUrl && currentPlayer.trackArtUrl.length > 0)
            return currentPlayer.trackArtUrl;
        if (currentPlayer && currentPlayer.trackImageUrl && currentPlayer.trackImageUrl.length > 0)
            return currentPlayer.trackImageUrl;
        if (typeof InirServices !== "undefined" && InirServices?.MprisController) {
            var u = InirServices.MprisController.artUrlOf(root.currentPlayer);
            if (u && u.length > 0) return u;
        }
        return "";
    }
    readonly property string identity: currentPlayer ? (currentPlayer.identity ?? "") : ""
    readonly property real progressFraction: {
        if (atollMpris && atollMpris.length > 0)
            return atollMpris.progress;
        if (currentPlayer && currentPlayer.length > 0)
            return Math.max(0.0, Math.min(1.0, currentPlayer.position / currentPlayer.length));
        return 0.0;
    }

    function seekTo(fraction) {
        if (atollMpris && typeof atollMpris.seek === "function") {
            atollMpris.seek(fraction);
        } else if (currentPlayer && currentPlayer.canSeek && currentPlayer.length > 0) {
            currentPlayer.position = Math.max(0, Math.min(currentPlayer.length, fraction * currentPlayer.length));
        }
    }

    readonly property bool hasTrack: hasPlayer && (root.title !== Translation.tr("No media"))

    property string displayTitle: ""
    property string displayArtist: ""
    property real titleOpacity: 1.0
    property real titleYOffset: 0.0

    property bool mediaHovered: false
    property bool _initialized: false

    readonly property bool anyMouseContained: dragOverlay.containsMouse || playBtnMouseArea.containsMouse || nextBtnMouseArea.containsMouse || prevBtnMouseArea.containsMouse || albumArtMouseArea.containsMouse

    onAnyMouseContainedChanged: {
        if (anyMouseContained) {
            hoverExitTimer.stop();
            if (!root.mediaHovered) {
                root.mediaHovered = true;
                if (root.dockContent) root.dockContent.onButtonEntered(root);
            }
        } else {
            hoverExitTimer.restart();
        }
    }

    Timer {
        id: hoverExitTimer
        interval: 80
        repeat: false
        onTriggered: {
            if (!root.anyMouseContained) {
                root.mediaHovered = false;
                if (root.dockContent) root.dockContent.onButtonExited(root);
            }
        }
    }

    function toFileUrl(path) {
        if (!path || path === "") return "";
        let s = String(path).trim();
        if (s.startsWith("http://") || s.startsWith("https://")) return s;
        let clean = s.replace(/^file:\/\//, "");
        return "file://" + clean;
    }
    function toLocalPath(urlOrPath) {
        if (!urlOrPath) return "";
        return String(urlOrPath).trim().replace(/^file:\/\//, "");
    }

    // ── Cover Art Resolution & Caching ────────────────────────────────────
    property string artDownloadLocation: root.toLocalPath(Directories.coverArt)
    property bool isLocalArt: root.artUrl.startsWith("file://") || root.artUrl.startsWith("/")
    property string artFileName: root.artUrl !== "" ? Qt.md5(root.artUrl) : ""
    property string artFilePath: root.artFileName !== "" ? `${root.artDownloadLocation}/${root.artFileName}` : ""
    property bool artDownloaded: false

    readonly property string effectiveArtSource: {
        if (atollMpris && atollMpris.persistentArtUrl && atollMpris.persistentArtUrl !== "") {
            return atollMpris.persistentArtUrl;
        }
        if (root.artDownloaded && root.artFilePath !== "") {
            return root.toFileUrl(root.artFilePath);
        }
        if (root.isLocalArt) {
            return root.toFileUrl(root.artUrl);
        }
        return root.artUrl;
    }

    Process {
        id: artDownloader
        onExited: (exitCode, exitStatus) => {
            root.artDownloaded = (exitCode === 0);
        }
    }

    function checkAndDownloadArt() {
        if (!root.artUrl || root.artUrl === "") {
            root.artDownloaded = false;
            return;
        }
        if (root.isLocalArt) {
            root.artDownloaded = true;
            return;
        }
        const dir = root.toLocalPath(root.artDownloadLocation);
        const file = root.toLocalPath(root.artFilePath);
        const temp = file + ".tmp";
        const url = root.artUrl;

        artDownloader.running = false;
        artDownloader.command = [
            "bash", "-c",
            `mkdir -p '${dir}' && ( [ -s '${file}' ] || (curl -4 -sSL '${url.replace(/'/g, "'\\''")}' -o '${temp}' && mv '${temp}' '${file}') )`
        ];
        artDownloader.running = true;
    }

    onArtUrlChanged: {
        root.checkAndDownloadArt();
    }

    // ── Dynamic Color Scheme & M3 Tokens ──────────────────────────────────
    readonly property bool useDynamicColors: (Config.options?.media?.dynamicAlbumColors ?? false) && (root.artDownloaded || root.isLocalArt)

    ColorQuantizer {
        id: colorQuantizer
        source: {
            if (atollMpris && atollMpris.persistentArtUrl && atollMpris.persistentArtUrl !== "")
                return atollMpris.persistentArtUrl;
            if (root.artDownloaded && root.artFilePath !== "")
                return root.toFileUrl(root.artFilePath);
            if (root.isLocalArt)
                return root.toFileUrl(root.artUrl);
            return "";
        }
        depth: 0
        rescaleSize: 1
    }

    property color artDominantColor: ColorUtils.mix(
        (colorQuantizer?.colors[0] ?? Appearance.colors.colPrimary),
        Appearance.colors.colPrimaryContainer, 0.8
    ) || Appearance.m3colors.m3secondaryContainer

    property QtObject blendedColors: AdaptedMaterialScheme {
        color: root.artDominantColor
    }

    // ── Semantic Material 3 Expressive Tokens with Guaranteed Contrast ────
    // Surface
    readonly property color cardBgColor: {
        if (root.useDynamicColors) {
            return root.mediaHovered
                ? ColorUtils.mix(blendedColors.colLayer1, blendedColors.colOnLayer1, 0.92)
                : blendedColors.colLayer1;
        }
        return root.mediaHovered ? Appearance.colors.colLayer1Hover : Appearance.colors.colLayer1Base;
    }

    // Typography
    readonly property color cardTextColor: root.useDynamicColors
        ? blendedColors.colOnLayer0
        : Appearance.colors.colOnSurface

    readonly property color cardSubtextColor: root.useDynamicColors
        ? blendedColors.colSubtext
        : Appearance.colors.colOnSurfaceVariant

    // Play / Pause Button
    readonly property color btnPlayBg: root.isPlaying
        ? (root.useDynamicColors ? blendedColors.colPrimary : Appearance.colors.colPrimary)
        : (root.useDynamicColors ? blendedColors.colPrimaryContainer : Appearance.colors.colPrimaryContainer)

    readonly property color btnPlayBgHover: root.isPlaying
        ? (root.useDynamicColors ? blendedColors.colPrimaryHover : Appearance.colors.colPrimaryHover)
        : (root.useDynamicColors ? blendedColors.colPrimaryContainerHover : Appearance.colors.colPrimaryContainerHover)

    readonly property color btnPlayIconColor: root.isPlaying
        ? (root.useDynamicColors ? blendedColors.colOnPrimary : Appearance.colors.colOnPrimary)
        : (root.useDynamicColors ? blendedColors.colOnPrimaryContainer : Appearance.colors.colOnPrimaryContainer)

    // Next Button
    readonly property color btnNextBg: root.useDynamicColors
        ? blendedColors.colSecondaryContainer
        : Appearance.colors.colSecondaryContainer

    readonly property color btnNextBgHover: root.useDynamicColors
        ? blendedColors.colSecondaryContainerHover
        : Appearance.colors.colSecondaryContainerHover

    readonly property color btnNextIconColor: root.useDynamicColors
        ? blendedColors.colOnSecondaryContainer
        : Appearance.colors.colOnSecondaryContainer

    // ── Track Text Transition Animation ────────────────────────────────────
    Connections {
        target: InirServices.MprisController
        function onTrackChanged(reverse) {
            root.displayTitle = root.title;
            root.displayArtist = root.artist;
        }
    }

    onTitleChanged: {
        if (root.displayTitle === "") {
            root.displayTitle = root.title;
            root.displayArtist = root.artist;
        } else if (songSwitchAnimation) {
            songSwitchAnimation.stop();
            songSwitchAnimation.start();
        }
    }

    onIdentityChanged: {
        if (root.displayTitle !== "" && songSwitchAnimation) {
            songSwitchAnimation.stop();
            songSwitchAnimation.start();
        }
    }

    SequentialAnimation {
        id: songSwitchAnimation
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "titleOpacity"
                to: 0.0
                duration: Appearance.reducedMotion ? 0 : 120
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: root
                property: "titleYOffset"
                to: -8
                duration: Appearance.reducedMotion ? 0 : 120
                easing.type: Easing.OutQuad
            }
        }
        PropertyAction { target: root; property: "displayTitle"; value: root.title }
        PropertyAction { target: root; property: "displayArtist"; value: root.artist }
        PropertyAction { target: root; property: "titleYOffset"; value: 8 }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "titleOpacity"
                to: 1.0
                duration: Appearance.reducedMotion ? 0 : 180
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: root
                property: "titleYOffset"
                to: 0.0
                duration: Appearance.reducedMotion ? 0 : 180
                easing.type: Easing.OutCubic
            }
        }
    }

    Component.onCompleted: {
        root.displayTitle = root.title;
        root.displayArtist = root.artist;
        root.checkAndDownloadArt();
        root._initialized = true;
    }

    // ── Content Structure ──────────────────────────────────────────────────
    Item {
        id: contentRoot
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        anchors.topMargin: 2
        anchors.bottomMargin: 2

        // Clean Boxy Glass Surface matching other widgets
        Rectangle {
            id: cardBg
            anchors.fill: parent
            radius: 8
            clip: true
            color: root.mediaHovered ? Qt.rgba(1.0, 1.0, 1.0, 0.22) : Qt.rgba(1.0, 1.0, 1.0, 0.12)
            border.color: root.mediaHovered ? Qt.rgba(1.0, 1.0, 1.0, 0.38) : Qt.rgba(1.0, 1.0, 1.0, 0.24)
            border.width: 1

            Behavior on color {
                enabled: !Appearance.reducedMotion
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(cardBg)
            }

            // ── Drag & Reorder Overlay (behind interactive buttons) ─────────
            MouseArea {
                id: dragOverlay
                anchors.fill: parent
                z: 0
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton
                preventStealing: true
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                property real pressCoord: 0
                property bool dragActive: false

                onPressed: (event) => {
                    if (event.button === Qt.LeftButton) {
                        pressCoord = root.isVertical ? event.y : event.x;
                    }
                }
                onPositionChanged: (event) => {
                    if (!pressed || !(event.buttons & Qt.LeftButton)) return;
                    var cur = root.isVertical ? event.y : event.x;
                    var dist = Math.abs(cur - pressCoord);
                    if (!dragActive && dist > 5 && root.delegateIndex >= 0) {
                        dragActive = true;
                        if (root.dockContent) root.dockContent.startItemDrag(root.delegateIndex, dragOverlay, event.x, event.y);
                    }
                    if (dragActive) {
                        if (root.dockContent) root.dockContent.moveItemDrag(dragOverlay, event.x, event.y);
                    }
                }
                onReleased: (event) => {
                    if (dragActive) {
                        dragActive = false;
                        if (root.dockContent) root.dockContent.endItemDrag();
                        return;
                    }
                    if (event.button === Qt.LeftButton) {
                        root.toggleMediaControls();
                    } else if (event.button === Qt.MiddleButton) {
                        root.togglePlaying();
                    } else if (event.button === Qt.RightButton || event.button === Qt.ForwardButton) {
                        root.nextTrack();
                    } else if (event.button === Qt.BackButton) {
                        root.prevTrack();
                    }
                }
                onCanceled: {
                    if (dragActive) {
                        dragActive = false;
                        if (root.dockContent) root.dockContent.cancelDrag();
                    }
                }
            }

            // ── Horizontal Layout (3 slots: Artwork squircle, Track info, Transport buttons) ──
            Item {
                id: horizontalView
                anchors.fill: parent
                visible: !root.isVertical

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 2
                    anchors.bottomMargin: 2
                    spacing: 8

                    // 1. Album Art with Smooth Squircle Shape & MultiEffect Mask
                    Rectangle {
                        id: albumArtWrapper
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: Math.max(26, Math.min(32, cardBg.height - 8))
                        Layout.preferredHeight: Layout.preferredWidth
                        radius: 7
                        color: Qt.rgba(1, 1, 1, 0.12)
                        clip: false

                        scale: albumArtMouseArea.pressed ? 0.94 : (albumArtMouseArea.containsMouse ? 1.04 : 1.0)
                        Behavior on scale {
                            enabled: !Appearance.reducedMotion
                            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                        }

                        Rectangle {
                            id: artMask
                            anchors.fill: parent
                            radius: albumArtWrapper.radius
                            visible: false
                            layer.enabled: true
                        }

                        Item {
                            id: artContent
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true

                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(1, 1, 1, 0.12)
                            }

                            Image {
                                id: artImage
                                anchors.fill: parent
                                source: root.effectiveArtSource
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                            }

                            Item {
                                anchors.fill: parent
                                visible: artImage.status !== Image.Ready || artImage.source === ""
                                MaterialSymbol {
                                    renderType: Text.CurveRendering
                                    anchors.centerIn: parent
                                    text: "music_note"
                                    iconSize: Math.round(albumArtWrapper.Layout.preferredWidth * 0.52)
                                    fill: 1
                                    color: Qt.rgba(1, 1, 1, 0.60)
                                }
                            }
                        }

                        MultiEffect {
                            anchors.fill: parent
                            source: artContent
                            maskEnabled: true
                            maskSource: artMask
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: albumArtWrapper.radius
                            color: "transparent"
                            border.color: Qt.rgba(1, 1, 1, 0.22)
                            border.width: 1
                        }

                        MouseArea {
                            id: albumArtMouseArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            preventStealing: true
                            property real pressCoord: 0
                            property bool dragActive: false

                            onPressed: (event) => {
                                if (event.button === Qt.LeftButton) {
                                    pressCoord = root.isVertical ? event.y : event.x;
                                }
                            }
                            onPositionChanged: (event) => {
                                if (!pressed || !(event.buttons & Qt.LeftButton)) return;
                                var cur = root.isVertical ? event.y : event.x;
                                var dist = Math.abs(cur - pressCoord);
                                if (!dragActive && dist > 5 && root.delegateIndex >= 0) {
                                    dragActive = true;
                                    if (root.dockContent) root.dockContent.startItemDrag(root.delegateIndex, albumArtMouseArea, event.x, event.y);
                                }
                                if (dragActive && root.dockContent) {
                                    root.dockContent.moveItemDrag(albumArtMouseArea, event.x, event.y);
                                }
                            }
                            onReleased: (event) => {
                                if (dragActive) {
                                    dragActive = false;
                                    if (root.dockContent) root.dockContent.endItemDrag();
                                    return;
                                }
                                if (event.button === Qt.LeftButton) {
                                    root.toggleMediaControls();
                                }
                            }
                            onCanceled: {
                                if (dragActive) {
                                    dragActive = false;
                                    if (root.dockContent) root.dockContent.cancelDrag();
                                }
                            }
                        }
                    }

                    // 2. Track Title, Artist, & Mini Scrubber Pill (Safely contained)
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 0
                        clip: true

                        StyledText {
                            Layout.fillWidth: true
                            font.pixelSize: Math.max(9, Math.min(10.5, Math.round(cardBg.height * 0.21)))
                            font.weight: Font.DemiBold
                            font.styleName: "Rounded"
                            color: "#ffffff"
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.60)
                            text: root.displayTitle
                            maximumLineCount: 1
                            elide: Text.ElideRight
                            opacity: root.titleOpacity
                            transform: Translate { y: root.titleYOffset }
                            verticalAlignment: Text.AlignVCenter
                        }

                        StyledText {
                            Layout.fillWidth: true
                            font.pixelSize: Math.max(8, Math.min(9.5, Math.round(cardBg.height * 0.18)))
                            font.weight: Font.Medium
                            color: Qt.rgba(1, 1, 1, 0.85)
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.60)
                            text: root.displayArtist
                            maximumLineCount: 1
                            elide: Text.ElideRight
                            opacity: root.titleOpacity
                            transform: Translate { y: root.titleYOffset }
                            verticalAlignment: Text.AlignVCenter
                        }

                        // Mini Scrubber Progress Bar
                        Item {
                            id: miniProgressTrack
                            Layout.fillWidth: true
                            Layout.preferredHeight: 3
                            Layout.topMargin: 2
                            Layout.bottomMargin: 0

                            Rectangle {
                                id: miniProgressBar
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: miniScrubMouse.containsMouse || miniScrubMouse.pressed ? 3.5 : 2
                                radius: height / 2
                                color: Qt.rgba(1, 1, 1, 0.20)

                                Behavior on height {
                                    NumberAnimation { duration: 100 }
                                }

                                // Progress Fill
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: Math.max(0, Math.min(parent.width, parent.width * root.progressFraction))
                                    radius: parent.radius
                                    color: Qt.rgba(1, 1, 1, 0.85)
                                }
                            }

                            // Progress Handle Dot
                            Rectangle {
                                anchors.verticalCenter: miniProgressBar.verticalCenter
                                x: Math.max(0, Math.min(miniProgressBar.width - width, miniProgressBar.width * root.progressFraction - width / 2))
                                width: miniScrubMouse.containsMouse || miniScrubMouse.pressed ? 5 : 3.5
                                height: width
                                radius: width / 2
                                color: "#ffffff"
                                visible: root.hasPlayer && root.hasTrack

                                Behavior on width {
                                    NumberAnimation { duration: 100 }
                                }
                            }

                            MouseArea {
                                id: miniScrubMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                preventStealing: true

                                onPressed: (mouse) => {
                                    var frac = Math.max(0, Math.min(1.0, mouse.x / width));
                                    root.seekTo(frac);
                                }
                                onPositionChanged: (mouse) => {
                                    if (pressed) {
                                        var frac = Math.max(0, Math.min(1.0, mouse.x / width));
                                        root.seekTo(frac);
                                    }
                                }
                            }
                        }
                    }

                    // 3. Circular Transport Buttons: Previous (<<), Play/Pause (> / ||), Next (>>)
                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 4
                        z: 5

                        // Previous Button (<<)
                        Rectangle {
                            id: prevBtn
                            readonly property real btnSize: Math.max(18, Math.min(21, cardBg.height - 20))
                            implicitWidth: btnSize
                            implicitHeight: btnSize
                            radius: btnSize / 2
                            color: prevBtnMouseArea.pressed ? Qt.rgba(1, 1, 1, 0.36)
                                 : (prevBtnMouseArea.containsMouse ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(1, 1, 1, 0.14))
                            border.color: Qt.rgba(1, 1, 1, 0.22)
                            border.width: 1
                            scale: prevBtnMouseArea.pressed ? 0.90 : (prevBtnMouseArea.containsMouse ? 1.06 : 1.0)

                            Behavior on color {
                                enabled: !Appearance.reducedMotion
                                NumberAnimation { duration: 120 }
                            }
                            Behavior on scale {
                                enabled: !Appearance.reducedMotion
                                NumberAnimation { duration: 100 }
                            }

                            MaterialSymbol {
                                renderType: Text.CurveRendering
                                anchors.centerIn: parent
                                text: "fast_rewind"
                                iconSize: Math.round(prevBtn.height * 0.50)
                                fill: 1
                                color: Qt.rgba(1, 1, 1, 0.90)
                            }

                            MouseArea {
                                id: prevBtnMouseArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                preventStealing: true
                                onClicked: root.prevTrack()
                            }
                        }

                        // Play/Pause Button (> / ||)
                        Rectangle {
                            id: playBtn
                            readonly property real btnSize: Math.max(22, Math.min(26, cardBg.height - 14))
                            implicitWidth: btnSize
                            implicitHeight: btnSize
                            radius: btnSize / 2
                            color: playBtnMouseArea.pressed ? Qt.rgba(1, 1, 1, 0.42)
                                 : (playBtnMouseArea.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.16))
                            border.color: Qt.rgba(1, 1, 1, 0.25)
                            border.width: 1
                            scale: playBtnMouseArea.pressed ? 0.90 : (playBtnMouseArea.containsMouse ? 1.06 : 1.0)

                            Behavior on color {
                                enabled: !Appearance.reducedMotion
                                NumberAnimation { duration: 120 }
                            }
                            Behavior on scale {
                                enabled: !Appearance.reducedMotion
                                NumberAnimation { duration: 100 }
                            }

                            MaterialSymbol {
                                renderType: Text.CurveRendering
                                anchors.centerIn: parent
                                text: root.isPlaying ? "pause" : "play_arrow"
                                iconSize: Math.round(playBtn.height * 0.52)
                                fill: 1
                                color: "#ffffff"
                            }

                            MouseArea {
                                id: playBtnMouseArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                preventStealing: true
                                onClicked: root.togglePlaying()
                            }
                        }

                        // Next Button (>>)
                        Rectangle {
                            id: nextBtn
                            readonly property real btnSize: Math.max(18, Math.min(21, cardBg.height - 20))
                            implicitWidth: btnSize
                            implicitHeight: btnSize
                            radius: btnSize / 2
                            color: nextBtnMouseArea.pressed ? Qt.rgba(1, 1, 1, 0.36)
                                 : (nextBtnMouseArea.containsMouse ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(1, 1, 1, 0.14))
                            border.color: Qt.rgba(1, 1, 1, 0.22)
                            border.width: 1
                            scale: nextBtnMouseArea.pressed ? 0.90 : (nextBtnMouseArea.containsMouse ? 1.06 : 1.0)

                            Behavior on color {
                                enabled: !Appearance.reducedMotion
                                NumberAnimation { duration: 120 }
                            }
                            Behavior on scale {
                                enabled: !Appearance.reducedMotion
                                NumberAnimation { duration: 100 }
                            }

                            MaterialSymbol {
                                renderType: Text.CurveRendering
                                anchors.centerIn: parent
                                text: "fast_forward"
                                iconSize: Math.round(nextBtn.height * 0.50)
                                fill: 1
                                color: Qt.rgba(1, 1, 1, 0.90)
                            }

                            MouseArea {
                                id: nextBtnMouseArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                preventStealing: true
                                onClicked: root.nextTrack()
                            }
                        }
                    }
                }
            }

            Item {
                id: verticalView
                anchors.fill: parent
                visible: root.isVertical

                Rectangle {
                    id: vertArtWrapper
                    anchors.fill: parent
                    anchors.margins: 3
                    radius: Math.min(width * 0.28, Appearance.rounding.small)
                    color: root.btnNextBg
                    clip: true

                    MaterialSymbol {
                        renderType: Text.CurveRendering
                        anchors.centerIn: parent
                        text: "music_note"
                        iconSize: Math.round(parent.width * 0.55)
                        fill: 1
                        color: root.btnNextIconColor
                        visible: vertArtImg.status !== Image.Ready || vertArtImg.source === ""
                    }

                    Image {
                        id: vertArtImg
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        cache: true
                        asynchronous: true
                        source: root.effectiveArtSource
                        visible: status === Image.Ready && source !== ""
                    }
                }

                // Morphing Play/Pause Badge Overlay in Vertical Mode
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.60
                    height: width
                    radius: root.isPlaying ? Appearance.rounding.small : (height / 2)
                    color: ColorUtils.transparentize(root.btnPlayBg, root.mediaHovered ? 0.05 : 0.25)
                    scale: root.mediaHovered ? 1.08 : 0.95

                    Behavior on radius {
                        enabled: !Appearance.reducedMotion
                        NumberAnimation { duration: 250; easing.type: Easing.OutQuint }
                    }
                    Behavior on scale {
                        enabled: !Appearance.reducedMotion
                        NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                    }
                    Behavior on color {
                        enabled: !Appearance.reducedMotion
                        animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                    }

                    MaterialSymbol {
                        renderType: Text.CurveRendering
                        anchors.centerIn: parent
                        text: root.isPlaying ? "pause" : "play_arrow"
                        iconSize: Math.round(parent.height * 0.60)
                        fill: 1
                        color: root.btnPlayIconColor
                    }
                }
            }
        }
    }

    // ── Media Panel (Apple Liquid Glass Preview) ───────────────────────────
    DockContextMenuBase {
        id: mediaPanel
        anchorItem: root
        showHeader: false
        menuWidth: 360
        surfaceColor: Qt.rgba(0.11, 0.11, 0.11, 0.85)
        cardBorderWidth: 1
        cardBorderColor: Qt.rgba(1.0, 1.0, 1.0, 0.20)
        contentComponent: mediaPanelComponent
    }

    Component {
        id: mediaPanelComponent
        Utilities.MediaPanel {
            host: root
        }
    }

    // ── Tooltip ────────────────────────────────────────────────────────────
    DockTooltip {
        id: mediaTooltip
        parentItem: root
        text: root.hasTrack ? (root.displayTitle + " · " + root.displayArtist) : Translation.tr("No media")
        showTooltip: root.mediaHovered && !GlobalStates.mediaControlsOpen
        tooltipOffset: -root.dotMargin * 0.5
    }
}
