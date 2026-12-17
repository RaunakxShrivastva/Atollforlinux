// Ported from kelian-4/lickintosh (MIT / GPL-3.0 compatible) for Atoll / MacShell
import QtQuick
import QtMultimedia

Item {
    id: root

    property string source: ""
    property bool paused: false
    readonly property bool run: !root.paused && root.source !== ""
    readonly property bool ready: output.visible && player.position > 0

    onRunChanged: {
        if (root.run) player.play();
        else player.pause();
    }

    MediaPlayer {
        id: player
        source: root.source !== "" ? (root.source.indexOf("://") >= 0 ? root.source : "file://" + root.source) : ""
        loops: MediaPlayer.Infinite
        videoOutput: output
        audioOutput: null
        onSourceChanged: if (root.run && source !== "") player.play()
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia && root.run) player.play()
        onErrorOccurred: (error, errorString) => console.warn("[VideoWallpaper]", errorString)
    }

    VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        visible: player.playbackState !== MediaPlayer.StoppedState && player.hasVideo
    }
}
