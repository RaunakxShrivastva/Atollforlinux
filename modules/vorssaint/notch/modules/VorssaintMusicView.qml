import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import "../../../../theme"
import "../../../../services"
import "../../../../components"

Item {
    id: root

    property var mprisService: null
    MPRISService { id: localMpris }
    readonly property var mpris: mprisService ? mprisService : localMpris

    property var lyricsService: null
    LyricsService {
        id: localLyrics
        trackTitle: root.mpris ? root.mpris.trackTitle : ""
        trackArtist: root.mpris ? root.mpris.trackArtist : ""
        trackAlbum: root.mpris ? root.mpris.trackAlbum : ""
        position: root.mpris ? root.mpris.position : 0
        duration: root.mpris ? root.mpris.length : 0
        isPlaying: root.mpris ? root.mpris.isPlaying : false
        enabled: root.showLyrics && (root.mpris ? root.mpris.hasMedia : false)
    }
    readonly property var lyrics: lyricsService ? lyricsService : localLyrics

    implicitHeight: root.showLyrics ? 420 : 184
    implicitWidth: parent ? parent.width : 420

    property bool showLyrics: false
    signal toggleLyricsRequested()

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 12
        anchors.bottomMargin: 14
        spacing: 8

        // ── 1. Top Section: Album Artwork + Title/Artist + Single Lyrics Button ──
        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            // Album Artwork with Ambient Glow & App Badge (Matching Main Home Panel)
            Item {
                id: artBox
                Layout.preferredWidth: 68
                Layout.preferredHeight: 68
                Layout.alignment: Qt.AlignVCenter

                // Ambient glow behind artwork (fades in while playing)
                Image {
                    id: glowSource
                    anchors.centerIn: parent
                    width: parent.width * 1.25
                    height: parent.height * 1.30
                    source: coverImg.source
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                }

                MultiEffect {
                    source: glowSource
                    anchors.centerIn: glowSource
                    width: glowSource.width + 16
                    height: glowSource.height + 16
                    blurEnabled: true
                    blur: 0.85
                    blurMax: 36
                    opacity: (root.mpris && root.mpris.isPlaying && root.mpris.hasMedia) ? 0.70 : 0.0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 280 } }
                }

                HoverHandler { id: artHover }

                // Rounded squircle container with 3D tilt & playing scale animation
                Item {
                    id: artCard
                    anchors.fill: parent
                    scale: (root.mpris && root.mpris.isPlaying) ? 1.0 : 0.88
                    Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                    transform: [
                        Translate {
                            x: artHover.hovered ? (artHover.point.position.x / 68 - 0.5) * 8 : 0
                            y: artHover.hovered ? (artHover.point.position.y / 68 - 0.5) * 8 : 0
                            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }
                    ]

                    Rectangle {
                        id: artMask
                        anchors.fill: parent
                        radius: 12
                        visible: false
                        layer.enabled: true
                    }

                    Item {
                        id: artInner
                        anchors.fill: parent
                        visible: false
                        layer.enabled: true

                        Rectangle {
                            anchors.fill: parent
                            color: "#18181b"
                        }

                        Image {
                            id: coverImg
                            anchors.fill: parent
                            source: root.mpris ? (root.mpris.persistentArtUrl || root.mpris.artUrl || "") : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: !(root.mpris && root.mpris.hasMedia && coverImg.status === Image.Ready)
                            color: "#1c1c20"
                            SvgIcon {
                                anchors.centerIn: parent
                                iconName: "music.note"
                                color: Qt.rgba(1, 1, 1, 0.35)
                                implicitWidth: 26
                                implicitHeight: 26
                            }
                        }
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: artInner
                        maskEnabled: true
                        maskSource: artMask
                    }

                    // 1px inner specular border
                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: "transparent"
                        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.16)
                        border.width: 1
                    }
                }

                // App Badge on Bottom-Right Corner (like main Home panel MediaWidget)
                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: -3
                    anchors.bottomMargin: -3
                    width: 20
                    height: 20
                    radius: 10
                    color: "#0b0b0d"
                    border.color: Qt.rgba(1, 1, 1, 0.16)
                    border.width: 1
                    visible: root.mpris && root.mpris.hasMedia

                    Image {
                        id: appIcon
                        anchors.fill: parent
                        anchors.margins: 2
                        source: root.mpris ? root.mpris.appIconSource : ""
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        visible: status === Image.Ready
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        visible: !appIcon.visible
                        color: "#18181b"
                        SvgIcon {
                            anchors.centerIn: parent
                            iconName: (root.mpris && root.mpris.brandKey === "spotify") ? "spotify" : "music.note"
                            color: root.mpris ? root.mpris.brandColor : (Settings.accent || "#0a84ff")
                            implicitWidth: 12
                            implicitHeight: 12
                        }
                    }
                }
            }

            // Track Details: Title & Artist
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 3

                Text {
                    text: (root.mpris && root.mpris.hasMedia && root.mpris.trackTitle)
                        ? root.mpris.trackTitle : "No Media Playing"
                    font.family: Typography.family
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: "#ffffff"
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    text: (root.mpris && root.mpris.hasMedia && root.mpris.trackArtist)
                        ? root.mpris.trackArtist : "Not Playing"
                    font.family: Typography.family
                    font.pixelSize: 13
                    font.weight: Font.Normal
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.65)
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Top-Right: ONLY the Lyrics Button (Three lines removed as requested!)
            Rectangle {
                Layout.alignment: Qt.AlignTop | Qt.AlignRight
                width: 28
                height: 28
                radius: 14
                color: root.showLyrics
                    ? Qt.rgba(1.0, 1.0, 1.0, 0.22)
                    : (lyricsBtnMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : "transparent")
                border.color: root.showLyrics ? Qt.rgba(1.0, 1.0, 1.0, 0.35) : "transparent"
                border.width: 1

                SvgIcon {
                    anchors.centerIn: parent
                    iconName: "lyrics"
                    size: 16
                    color: root.showLyrics ? (Settings.accent || "#0a84ff") : Qt.rgba(1.0, 1.0, 1.0, lyricsBtnMouse.containsMouse ? 0.95 : 0.60)
                }

                MouseArea {
                    id: lyricsBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.showLyrics = !root.showLyrics;
                        root.toggleLyricsRequested();
                    }
                }
            }
        }

        // ── 2. Middle Section: Timeline Scrubber (1:03 ─────── -3:07) ──
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Elapsed time
            Text {
                text: root.formatTime(root.mpris ? root.mpris.position : 0)
                font.family: Typography.family
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: Qt.rgba(1.0, 1.0, 1.0, 0.60)
            }

            // Interactive Progress Bar
            Item {
                id: scrubBar
                Layout.fillWidth: true
                height: 16

                // Dark Track
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 3.5
                    radius: 1.75
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.22)

                    // White Filled Progress
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * Math.max(0, Math.min(1.0, root.mpris ? root.mpris.progress : 0))
                        radius: 1.75
                        color: "#ffffff"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onPressed: (mouse) => {
                        if (!root.mpris || !root.mpris.length) return;
                        var frac = Math.max(0, Math.min(1.0, mouse.x / width));
                        root.mpris.seek(frac * root.mpris.length);
                    }
                    onPositionChanged: (mouse) => {
                        if (pressed && root.mpris && root.mpris.length) {
                            var frac = Math.max(0, Math.min(1.0, mouse.x / width));
                            root.mpris.seek(frac * root.mpris.length);
                        }
                    }
                }
            }

            // Remaining time with minus sign (e.g. -3:07)
            Text {
                text: {
                    if (!root.mpris || !root.mpris.length) return "-0:00";
                    var rem = Math.max(0, root.mpris.length - root.mpris.position);
                    return "-" + root.formatTime(rem);
                }
                font.family: Typography.family
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: Qt.rgba(1.0, 1.0, 1.0, 0.60)
            }
        }

        // ── 3. Bottom Row: 5 Transport Controls Matching Reference Image 2 ──
        // (Shuffle  |◀  ▶/❚❚  ▶|  Repeat)
        RowLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            spacing: 0

            Item { Layout.fillWidth: true }

            RowLayout {
                spacing: 38
                Layout.alignment: Qt.AlignHCenter

                // 1. Shuffle Button (🔀, matching photo 2)
                TransportButton {
                    icon: "shuffle"
                    box: 32
                    glyphSize: 17
                    active: root.mpris ? root.mpris.shuffleActive : false
                    activeColor: Settings.accent || "#0a84ff"
                    onClicked: {
                        if (root.mpris) root.mpris.toggleShuffle();
                    }
                }

                // 2. Previous Track (|◀, matching photo 2)
                TransportButton {
                    icon: "backward.fill"
                    box: 32
                    glyphSize: 18
                    onClicked: {
                        if (root.mpris) root.mpris.previous();
                    }
                }

                // 3. Play / Pause Button (▶ / ❚❚, matching photo 2)
                TransportButton {
                    icon: (root.mpris && root.mpris.isPlaying) ? "pause.fill" : "play.fill"
                    box: 36
                    glyphSize: 22
                    onClicked: {
                        if (root.mpris) root.mpris.playPause();
                    }
                }

                // 4. Next Track (▶|, matching photo 2)
                TransportButton {
                    icon: "forward.fill"
                    box: 32
                    glyphSize: 18
                    onClicked: {
                        if (root.mpris) root.mpris.next();
                    }
                }

                // 5. Repeat Loop Button (🔁, matching photo 2)
                TransportButton {
                    icon: (root.mpris && root.mpris.loopOne) ? "repeat.1" : "repeat"
                    box: 32
                    glyphSize: 17
                    active: root.mpris ? root.mpris.looping : false
                    activeColor: Settings.accent || "#0a84ff"
                    onClicked: {
                        if (root.mpris) root.mpris.cycleLoop();
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }

        // ── 4. Synced Lyrics View (Expands vertically when lyrics button is clicked) ──
        Item {
            id: lyricsArea
            Layout.fillWidth: true
            Layout.fillHeight: root.showLyrics
            Layout.preferredHeight: root.showLyrics ? 245 : 0
            clip: true
            visible: Layout.preferredHeight > 0
            opacity: root.showLyrics ? 1.0 : 0.0

            Behavior on Layout.preferredHeight {
                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }

            Item {
                anchors.fill: parent

                SyncedLyricsList {
                    id: syncedLyrics
                    anchors.fill: parent
                    anchors.margins: 0
                    lines: root.lyrics ? root.lyrics.lines : []
                    duration: root.lyrics ? root.lyrics.duration : 0
                    availability: root.lyrics ? root.lyrics.availability : "unavailable"
                    currentIndex: root.lyrics ? root.lyrics.currentIndex : -1
                    sweepProgress: root.lyrics ? root.lyrics.sweepProgress : 0
                    placeholder: root.lyrics ? root.lyrics.placeholder : "Show lyrics here"
                    highlightStyle: Settings.lyricHighlightStyle || "sweep"
                    tint: (root.mpris && root.mpris.brandColor) ? root.mpris.brandColor : (Settings.accent || "#0a84ff")
                    fontSize: 14
                    lineSpacing: 8
                    visible: root.lyrics && root.lyrics.lines && root.lyrics.lines.length > 0
                }

                // Placeholder / Loading indicator when no timed lyrics are available
                Item {
                    anchors.fill: parent
                    visible: !syncedLyrics.visible

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        SvgIcon {
                            Layout.alignment: Qt.AlignHCenter
                            iconName: (root.lyrics && root.lyrics.availability === "loading") ? "progress_activity" : "lyrics"
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.40)
                            size: 20
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: (root.lyrics && root.lyrics.availability === "loading")
                                ? "Searching lyrics..."
                                : "No lyrics available for this track"
                            font.family: Typography.family
                            font.pixelSize: 12
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.45)
                        }
                    }
                }
            }
        }
    }

    function formatTime(sec) {
        if (!sec || isNaN(sec) || sec < 0) return "0:00";
        var m = Math.floor(sec / 60);
        var s = Math.floor(sec % 60);
        return m + ":" + (s < 10 ? "0" : "") + s;
    }
}
