pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import stage.modules.common.functions
import stage.modules.common.widgets
import stage.services
import Quickshell
import Quickshell.Services.Mpris
import "../../../../services" as AtollServices
import "../clock"
import ".."

ColumnLayout {
    id: panel

    property var host: null

    implicitWidth: 344
    spacing: 12

    AtollServices.AudioService {
        id: audioService
    }

    readonly property MprisPlayer player: host?.currentPlayer ?? null
    readonly property var atollMpris: host?.atollMpris ?? null
    readonly property bool hasMedia: (player !== null) || (atollMpris?.hasMedia ?? false)
    readonly property bool isPlaying: player?.isPlaying ?? (atollMpris?.isPlaying ?? false)

    readonly property string displayTitle: {
        if (player && player.trackTitle && player.trackTitle.length > 0)
            return player.trackTitle;
        if (atollMpris && atollMpris.trackTitle && atollMpris.trackTitle !== "No Media Playing")
            return atollMpris.trackTitle;
        return Translation.tr("No Media Playing");
    }

    readonly property string displayArtist: {
        if (player && player.trackArtist && player.trackArtist.length > 0)
            return player.trackArtist;
        if (atollMpris && atollMpris.trackArtist && atollMpris.trackArtist !== "Atoll for Linux")
            return atollMpris.trackArtist;
        return Translation.tr("Unknown Artist");
    }

    readonly property string displayAlbum: player?.trackAlbum ?? ""
    readonly property string artSource: host?.effectiveArtSource ?? (atollMpris?.persistentArtUrl || atollMpris?.artUrl || "")
    readonly property string playerIdentity: player?.identity ?? (atollMpris?.playerIdentity || "Media Player")

    // Position & Duration
    readonly property real position: atollMpris?.position ?? (player ? player.position : 0)
    readonly property real length: atollMpris?.length ?? (player ? player.length : 0)
    readonly property real progress: length > 0 ? Math.min(1.0, Math.max(0.0, position / length)) : 0.0

    // Transport states
    readonly property bool shuffleActive: atollMpris?.shuffleActive ?? (player ? player.shuffle === true : false)
    readonly property bool loopActive: atollMpris?.looping ?? (player ? player.loopState !== MprisLoopState.None : false)
    readonly property bool loopOne: atollMpris?.loopingOne ?? (player ? player.loopState === MprisLoopState.Track : false)

    readonly property color brandColor: atollMpris?.brandColor ?? "#ffffff"

    function formatTime(sec) {
        if (!sec || isNaN(sec) || sec <= 0) return "0:00";
        var m = Math.floor(sec / 60);
        var s = Math.floor(sec % 60);
        return m + ":" + (s < 10 ? "0" : "") + s;
    }

    function seekToFraction(frac) {
        if (atollMpris && typeof atollMpris.seek === "function") {
            atollMpris.seek(frac);
        } else if (player && player.canSeek && player.length > 0) {
            player.position = Math.max(0, Math.min(player.length, frac * player.length));
        }
    }

    function togglePlay() {
        if (host && typeof host.togglePlaying === "function") {
            host.togglePlaying();
        } else if (player) {
            player.togglePlaying();
        }
    }

    function nextTrack() {
        if (host && typeof host.nextTrack === "function") {
            host.nextTrack();
        } else if (player) {
            player.next();
        }
    }

    function prevTrack() {
        if (host && typeof host.prevTrack === "function") {
            host.prevTrack();
        } else if (player) {
            player.previous();
        }
    }

    function toggleShuffle() {
        if (atollMpris && typeof atollMpris.toggleShuffle === "function") {
            atollMpris.toggleShuffle();
        } else if (player && player.shuffleSupported) {
            player.shuffle = !player.shuffle;
        }
    }

    function cycleLoop() {
        if (atollMpris && typeof atollMpris.cycleLoop === "function") {
            atollMpris.cycleLoop();
        } else if (player && player.loopSupported) {
            if (player.loopState === MprisLoopState.None) player.loopState = MprisLoopState.Playlist;
            else if (player.loopState === MprisLoopState.Playlist) player.loopState = MprisLoopState.Track;
            else player.loopState = MprisLoopState.None;
        }
    }

    // ── Integrated macOS Apple Glass Header ──
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        // App Pill with icon and title
        Rectangle {
            implicitHeight: 28
            implicitWidth: headerAppRow.implicitWidth + 16
            radius: 14
            color: Qt.rgba(1, 1, 1, 0.12)
            border.color: Qt.rgba(1, 1, 1, 0.20)
            border.width: 1

            RowLayout {
                id: headerAppRow
                anchors.centerIn: parent
                spacing: 6

                MaterialSymbol {
                    renderType: Text.CurveRendering
                    text: "music_note"
                    iconSize: 14
                    color: "#ffffff"
                }

                StyledText {
                    text: panel.playerIdentity
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: "#ffffff"
                }
            }
        }

        // Status Pill: Playing / Paused (Apple Frosted Glass)
        Rectangle {
            implicitHeight: 24
            implicitWidth: statusText.implicitWidth + 14
            radius: 12
            color: panel.isPlaying ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
            border.color: panel.isPlaying ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.16)
            border.width: 1

            StyledText {
                id: statusText
                anchors.centerIn: parent
                text: panel.isPlaying ? Translation.tr("Playing") : (panel.hasMedia ? Translation.tr("Paused") : Translation.tr("Idle"))
                font.pixelSize: 10
                font.weight: Font.DemiBold
                color: panel.isPlaying ? "#ffffff" : Qt.rgba(1, 1, 1, 0.65)
            }
        }

        Item { Layout.fillWidth: true }

        // Multi-player switcher chips
        RowLayout {
            spacing: 4
            visible: Mpris.players.values.length > 1

            Repeater {
                model: Mpris.players.values
                delegate: Rectangle {
                    id: chip
                    required property MprisPlayer modelData
                    readonly property bool chosen: panel.player === modelData
                    implicitHeight: 24
                    implicitWidth: chipLabel.implicitWidth + 14
                    radius: 12
                    color: chosen ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.08)
                    border.color: chosen ? Qt.rgba(1, 1, 1, 0.45) : Qt.rgba(1, 1, 1, 0.15)
                    border.width: 1

                    StyledText {
                        id: chipLabel
                        anchors.centerIn: parent
                        text: chip.modelData.identity || "Player"
                        font.pixelSize: 10
                        font.weight: chip.chosen ? Font.Bold : Font.Normal
                        color: "#ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: chip.modelData.play()
                    }
                }
            }
        }
    }

    // ── Empty State ──
    ColumnLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignHCenter
        visible: !panel.hasMedia
        spacing: 8

        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 64
            implicitHeight: 64

            Rectangle {
                anchors.fill: parent
                radius: 32
                color: Qt.rgba(1, 1, 1, 0.10)
                border.color: Qt.rgba(1, 1, 1, 0.20)
                border.width: 1

                MaterialSymbol {
                    renderType: Text.CurveRendering
                    anchors.centerIn: parent
                    text: "music_off"
                    iconSize: 32
                    color: Qt.rgba(1, 1, 1, 0.65)
                }
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: Translation.tr("No Media Playing")
            font.pixelSize: Appearance.font.pixelSize.large
            font.weight: Font.Bold
            color: "#ffffff"
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: Translation.tr("Start playback in your music player or browser")
            font.pixelSize: Appearance.font.pixelSize.small
            color: Qt.rgba(1, 1, 1, 0.65)
        }
    }

    // ── Active Player View ──
    ColumnLayout {
        Layout.fillWidth: true
        visible: panel.hasMedia
        spacing: 12

        // Row 1: Album Art + Track Title & Artist
        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            // Album Artwork Container
            Item {
                id: artContainer
                implicitWidth: 84
                implicitHeight: 84
                Layout.alignment: Qt.AlignVCenter

                // Shadow glow behind art (Neutral Apple Drop Shadow, no color tint)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -2
                    radius: 16
                    color: Qt.rgba(0, 0, 0, 0.45)
                    opacity: panel.isPlaying ? 1.0 : 0.0
                    visible: panel.isPlaying

                    Behavior on opacity {
                        NumberAnimation { duration: 300 }
                    }
                }

                Rectangle {
                    id: artMask
                    anchors.fill: parent
                    radius: 14
                    visible: false
                    layer.enabled: true
                }

                Item {
                    id: artWrapper
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true

                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(1, 1, 1, 0.12)
                    }

                    Image {
                        id: coverImage
                        anchors.fill: parent
                        source: panel.artSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                    }

                    Item {
                        anchors.fill: parent
                        visible: coverImage.status !== Image.Ready || coverImage.source === ""

                        MaterialSymbol {
                            renderType: Text.CurveRendering
                            anchors.centerIn: parent
                            text: "music_note"
                            iconSize: 42
                            fill: 1
                            color: Qt.rgba(1, 1, 1, 0.50)
                        }
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    source: artWrapper
                    maskEnabled: true
                    maskSource: artMask
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: "transparent"
                    border.color: Qt.rgba(1, 1, 1, 0.22)
                    border.width: 1
                }
            }

            // Track Details
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 3

                StyledText {
                    Layout.fillWidth: true
                    text: panel.displayTitle
                    font.pixelSize: 15
                    font.weight: Font.Bold
                    font.styleName: "Rounded"
                    color: "#ffffff"
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                StyledText {
                    Layout.fillWidth: true
                    text: panel.displayArtist
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: Qt.rgba(1, 1, 1, 0.70)
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                // Album / Tag Pill
                Rectangle {
                    Layout.topMargin: 4
                    visible: panel.displayAlbum !== "" || panel.playerIdentity !== ""
                    implicitHeight: 20
                    implicitWidth: appTagRow.implicitWidth + 12
                    radius: 10
                    color: Qt.rgba(1, 1, 1, 0.12)
                    border.color: Qt.rgba(1, 1, 1, 0.20)
                    border.width: 1

                    RowLayout {
                        id: appTagRow
                        anchors.centerIn: parent
                        spacing: 4

                        StyledText {
                            text: panel.displayAlbum !== "" ? panel.displayAlbum : panel.playerIdentity
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        // Row 2: Scrubber / Timeline
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            // Interactive Apple Glass Progress Bar
            Item {
                id: scrubberTrack
                Layout.fillWidth: true
                implicitHeight: 18

                // Track background
                Rectangle {
                    id: trackBg
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: scrubMouse.containsMouse || scrubMouse.drag.active ? 6 : 4
                    radius: height / 2
                    color: Qt.rgba(1, 1, 1, 0.18)

                    Behavior on height {
                        NumberAnimation { duration: 120 }
                    }

                    // Progress Fill
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.max(0, Math.min(parent.width, parent.width * (scrubMouse.drag.active ? scrubHandle.x / Math.max(1, (scrubTrackWidth)) : panel.progress)))
                        radius: parent.radius
                        color: "#ffffff"
                    }
                }

                readonly property real scrubTrackWidth: trackBg.width - 12

                // Handle
                Rectangle {
                    id: scrubHandle
                    y: (parent.height - height) / 2
                    x: Math.max(0, Math.min(scrubberTrack.scrubTrackWidth, scrubberTrack.scrubTrackWidth * panel.progress))
                    width: scrubMouse.containsMouse || scrubMouse.drag.active ? 14 : 10
                    height: width
                    radius: width / 2
                    color: "#ffffff"
                    visible: panel.length > 0

                    Behavior on width {
                        NumberAnimation { duration: 120 }
                    }
                }

                MouseArea {
                    id: scrubMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true

                    onPressed: (mouse) => {
                        var frac = Math.max(0, Math.min(1.0, mouse.x / width));
                        panel.seekToFraction(frac);
                    }
                    onPositionChanged: (mouse) => {
                        if (pressed) {
                            var frac = Math.max(0, Math.min(1.0, mouse.x / width));
                            panel.seekToFraction(frac);
                        }
                    }
                }
            }

            // Timestamps
            RowLayout {
                Layout.fillWidth: true

                StyledText {
                    text: panel.formatTime(panel.position)
                    font.pixelSize: 11
                    color: Qt.rgba(1, 1, 1, 0.65)
                }

                Item { Layout.fillWidth: true }

                StyledText {
                    text: panel.formatTime(panel.length)
                    font.pixelSize: 11
                    color: Qt.rgba(1, 1, 1, 0.65)
                }
            }
        }

        // Row 3: macOS Apple Glass Transport Controls (Shuffle, Prev, Play/Pause, Next, Loop)
        RowLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            spacing: 12

            Item { Layout.fillWidth: true }

            // Shuffle Button
            Rectangle {
                id: shuffleBtn
                implicitWidth: 36
                implicitHeight: 36
                radius: 18
                color: panel.shuffleActive ? Qt.rgba(1, 1, 1, 0.32)
                     : (shuffleMouse.pressed ? Qt.rgba(1, 1, 1, 0.22)
                     : (shuffleMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)))
                border.color: Qt.rgba(1, 1, 1, 0.22)
                border.width: 1
                scale: shuffleMouse.pressed ? 0.92 : 1.0

                Behavior on scale { NumberAnimation { duration: 100 } }
                Behavior on color { NumberAnimation { duration: 120 } }

                MaterialSymbol {
                    renderType: Text.CurveRendering
                    anchors.centerIn: parent
                    text: "shuffle"
                    iconSize: 18
                    color: panel.shuffleActive ? "#ffffff" : Qt.rgba(1, 1, 1, 0.70)
                }

                MouseArea {
                    id: shuffleMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    onClicked: panel.toggleShuffle()
                }
            }

            // Previous Button
            Rectangle {
                id: prevBtn
                implicitWidth: 40
                implicitHeight: 40
                radius: 20
                color: prevMouse.pressed ? Qt.rgba(1, 1, 1, 0.26)
                     : (prevMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.12))
                border.color: Qt.rgba(1, 1, 1, 0.22)
                border.width: 1
                scale: prevMouse.pressed ? 0.92 : 1.0

                Behavior on scale { NumberAnimation { duration: 100 } }
                Behavior on color { NumberAnimation { duration: 120 } }

                MaterialSymbol {
                    renderType: Text.CurveRendering
                    anchors.centerIn: parent
                    text: "skip_previous"
                    iconSize: 22
                    color: "#ffffff"
                }

                MouseArea {
                    id: prevMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    onClicked: panel.prevTrack()
                }
            }

            // Play / Pause Button (Prominent Apple White Glass)
            Rectangle {
                id: playPauseBtn
                implicitWidth: 48
                implicitHeight: 48
                radius: 24
                color: "#ffffff"
                scale: playPauseMouse.pressed ? 0.92 : 1.0

                Behavior on scale { NumberAnimation { duration: 100 } }

                MaterialSymbol {
                    renderType: Text.CurveRendering
                    anchors.centerIn: parent
                    text: panel.isPlaying ? "pause" : "play_arrow"
                    iconSize: 28
                    fill: 1
                    color: "#1c1c1e"
                }

                MouseArea {
                    id: playPauseMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    onClicked: panel.togglePlay()
                }
            }

            // Next Button
            Rectangle {
                id: nextBtn
                implicitWidth: 40
                implicitHeight: 40
                radius: 20
                color: nextMouse.pressed ? Qt.rgba(1, 1, 1, 0.26)
                     : (nextMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.12))
                border.color: Qt.rgba(1, 1, 1, 0.22)
                border.width: 1
                scale: nextMouse.pressed ? 0.92 : 1.0

                Behavior on scale { NumberAnimation { duration: 100 } }
                Behavior on color { NumberAnimation { duration: 120 } }

                MaterialSymbol {
                    renderType: Text.CurveRendering
                    anchors.centerIn: parent
                    text: "skip_next"
                    iconSize: 22
                    color: "#ffffff"
                }

                MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    onClicked: panel.nextTrack()
                }
            }

            // Loop / Repeat Button
            Rectangle {
                id: loopBtn
                implicitWidth: 36
                implicitHeight: 36
                radius: 18
                color: panel.loopActive ? Qt.rgba(1, 1, 1, 0.32)
                     : (loopMouse.pressed ? Qt.rgba(1, 1, 1, 0.22)
                     : (loopMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)))
                border.color: Qt.rgba(1, 1, 1, 0.22)
                border.width: 1
                scale: loopMouse.pressed ? 0.92 : 1.0

                Behavior on scale { NumberAnimation { duration: 100 } }
                Behavior on color { NumberAnimation { duration: 120 } }

                MaterialSymbol {
                    renderType: Text.CurveRendering
                    anchors.centerIn: parent
                    text: panel.loopOne ? "repeat_one" : "repeat"
                    iconSize: 18
                    color: panel.loopActive ? "#ffffff" : Qt.rgba(1, 1, 1, 0.70)
                }

                MouseArea {
                    id: loopMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    onClicked: panel.cycleLoop()
                }
            }

            Item { Layout.fillWidth: true }
        }

        // Row 4: Apple Glass Volume Control Bar
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            spacing: 8

            // Volume Mute/Unmute Icon Button
            Rectangle {
                implicitWidth: 30
                implicitHeight: 30
                radius: 15
                color: muteMouse.pressed ? Qt.rgba(1, 1, 1, 0.22)
                     : (muteMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent")
                border.color: muteMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.20) : "transparent"
                border.width: 1

                MaterialSymbol {
                    renderType: Text.CurveRendering
                    anchors.centerIn: parent
                    text: audioService.muted ? "volume_off"
                        : (audioService.volume > 0.5 ? "volume_up"
                        : (audioService.volume > 0 ? "volume_down" : "volume_mute"))
                    iconSize: 18
                    color: audioService.muted ? "#e53e3e" : "#ffffff"
                }

                MouseArea {
                    id: muteMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    onClicked: audioService.toggleMute()
                }
            }

            // Volume Slider
            Item {
                id: volSlider
                Layout.fillWidth: true
                implicitHeight: 18

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: volMouse.containsMouse || volMouse.pressed ? 6 : 4
                    radius: height / 2
                    color: Qt.rgba(1, 1, 1, 0.18)

                    Behavior on height {
                        NumberAnimation { duration: 120 }
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * (audioService.muted ? 0 : audioService.volume)
                        radius: parent.radius
                        color: audioService.muted ? Qt.rgba(1, 1, 1, 0.35) : "#ffffff"
                    }
                }

                MouseArea {
                    id: volMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true

                    onPressed: (mouse) => {
                        var frac = Math.max(0, Math.min(1.0, mouse.x / width));
                        audioService.setVolume(frac);
                    }
                    onPositionChanged: (mouse) => {
                        if (pressed) {
                            var frac = Math.max(0, Math.min(1.0, mouse.x / width));
                            audioService.setVolume(frac);
                        }
                    }
                }
            }

            // Volume percentage label
            StyledText {
                text: audioService.muted ? Translation.tr("Muted") : (Math.round(audioService.volume * 100) + "%")
                font.pixelSize: 11
                color: Qt.rgba(1, 1, 1, 0.65)
                Layout.preferredWidth: 36
                horizontalAlignment: Text.AlignRight
            }
        }
    }
}
