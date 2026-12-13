import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtMultimedia
import Quickshell

Item {
    id: root
    implicitWidth: style === "original" ? 180 : 236
    implicitHeight: style === "original" ? 170 : 34
    width: implicitWidth
    height: implicitHeight

    // "idle" | "scanning" | "success" | "failed" | "paused_untrusted_place"
    property string state: "idle"
    // "original" (large square drop-down) | "minimal" (compact flanking strip)
    property string style: "original"

    readonly property string assetBase: decodeURIComponent(String(Quickshell.shellDir).replace(/^file:\/\//, "")) + "/assets/glance/"

    // Breathing pulse while scanning (Glance NotchOverlayView scanPulse)
    property real scanPulse: 1.0
    SequentialAnimation {
        running: root.state === "scanning" && root.visible
        loops: Animation.Infinite
        NumberAnimation { target: root; property: "scanPulse"; to: 0.90; duration: 750; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "scanPulse"; to: 1.0; duration: 750; easing.type: Easing.InOutSine }
    }

    onStateChanged: syncPlayback()
    onVisibleChanged: syncPlayback()

    function syncPlayback() {
        if (!visible || state === "idle" || state === "paused_untrusted_place") {
            scanPlayer.stop();
            resolvePlayer.stop();
            return;
        }
        if (state === "scanning") {
            resolvePlayer.stop();
            scanPlayer.source = "file://" + assetBase + "idleanimation.mp4";
            scanPlayer.loops = MediaPlayer.Infinite;
            scanPlayer.play();
        } else if (state === "success") {
            scanPlayer.stop();
            resolvePlayer.source = "file://" + assetBase + "unlockanimation.mp4";
            resolvePlayer.loops = 1;
            resolvePlayer.play();
        } else if (state === "failed") {
            scanPlayer.stop();
            resolvePlayer.source = "file://" + assetBase + "unsuccessfulunlockanimation.mp4";
            resolvePlayer.loops = 1;
            resolvePlayer.play();
        }
    }

    // Shared exact Glance video surface (idleanimation / unlockanimation / unsuccessfulunlockanimation)
    Item {
        id: mediaBox
        width: root.style === "original" ? 156 : 28
        height: root.style === "original" ? 156 : 28
        anchors.centerIn: root.style === "original" ? parent : undefined
        anchors.right: root.style === "minimal" ? parent.right : undefined
        anchors.rightMargin: root.style === "minimal" ? 12 : 0
        anchors.verticalCenter: root.style === "minimal" ? parent.verticalCenter : undefined
        visible: root.state !== "paused_untrusted_place" && root.state !== "idle"
        scale: root.state === "scanning" ? root.scanPulse : 1.0

        // Still frame fallback (exact Glance unlockstatic.png) while MP4 initializes
        Image {
            anchors.fill: parent
            source: "file://" + root.assetBase + "unlockstatic.png"
            fillMode: Image.PreserveAspectFit
            visible: scanOutput.visible === false && resolveOutput.visible === false
        }

        MediaPlayer {
            id: scanPlayer
            videoOutput: scanOutput
            audioOutput: null
        }
        VideoOutput {
            id: scanOutput
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectFit
            visible: root.state === "scanning"
        }

        MediaPlayer {
            id: resolvePlayer
            videoOutput: resolveOutput
            audioOutput: null
            // Glance ScanAnimationView: hold final frame (actionAtItemEnd = .none) instead of clearing to black
            onPositionChanged: {
                if (duration > 0 && position >= duration - 60 && loops === 1 && playbackState === MediaPlayer.PlayingState) {
                    pause();
                }
            }
        }
        VideoOutput {
            id: resolveOutput
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectFit
            visible: root.state === "success" || root.state === "failed"
        }
    }

    // Minimal mode leading lock icon (matches Glance MinimalUnlockView.swift)
    Shape {
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        height: 20
        visible: root.style === "minimal" && root.state !== "idle" && root.state !== "paused_untrusted_place"
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.state === "success" ? "#30D158"
                       : (root.state === "failed" ? "#FF453A" : "#FFFFFF")
            strokeWidth: 2.0
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"
            startX: 5.5; startY: root.state === "success" ? 6.5 : 8.5
            PathLine { x: 5.5; y: root.state === "success" ? 3.5 : 5.5 }
            PathArc {
                x: 12.5
                y: root.state === "success" ? 3.5 : 5.5
                radiusX: 3.5
                radiusY: 3.5
            }
            PathLine {
                x: 12.5
                y: root.state === "success" ? 5.2 : 8.5
            }
        }
        ShapePath {
            strokeColor: root.state === "success" ? "#30D158"
                       : (root.state === "failed" ? "#FF453A" : "#FFFFFF")
            strokeWidth: 1.8
            fillColor: root.state === "success"
                       ? Qt.rgba(0.188, 0.820, 0.345, 0.25)
                       : Qt.rgba(1, 1, 1, 0.14)
            startX: 4; startY: 8.5
            PathLine { x: 14; y: 8.5 }
            PathLine { x: 14; y: 17 }
            PathLine { x: 4; y: 17 }
            PathLine { x: 4; y: 8.5 }
        }
    }

    // Untrusted Place notice (PlacesNoticeView.swift)
    RowLayout {
        anchors.centerIn: parent
        spacing: 10
        visible: root.state === "paused_untrusted_place"

        Shape {
            width: 18
            height: 18
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "#FFBE54"; strokeWidth: 2.0; capStyle: ShapePath.RoundCap; fillColor: "transparent"
                startX: 5; startY: 5; PathLine { x: 5; y: 7.5 }
            }
            ShapePath {
                strokeColor: "#FFBE54"; strokeWidth: 2.0; capStyle: ShapePath.RoundCap; fillColor: "transparent"
                startX: 13; startY: 5; PathLine { x: 13; y: 7.5 }
            }
            ShapePath {
                strokeColor: "#FFBE54"; strokeWidth: 2.0; capStyle: ShapePath.RoundCap; fillColor: "transparent"
                startX: 5; startY: 12
                PathQuad { x: 13; y: 12; controlX: 9; controlY: 15.5 }
            }
        }
        Text {
            text: "Paused (Untrusted Wi-Fi)"
            color: "#FFBE54"
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }
}
