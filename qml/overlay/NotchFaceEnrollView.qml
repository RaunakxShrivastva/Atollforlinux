import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Io

Item {
    id: root
    implicitWidth: 320
    implicitHeight: 364
    width: implicitWidth
    height: implicitHeight

    property bool active: false
    property string identityName: "User"

    signal closeRequested()
    signal enrollCompleted()

    readonly property color colBgPanel: "#000000"
    readonly property color colSurface: "#1E1E1E"
    readonly property color colPlaceholder: "#2F2F2F"
    readonly property color colAccent: "#3499FF"
    readonly property color colGranted: "#30D158"
    readonly property color colTextPrimary: "#FFFFFF"
    readonly property color colTextSecondary: "#949494"

    readonly property real cameraDiameter: 185
    readonly property real ringOuterDiameter: 200
    readonly property int tickCount: 80
    readonly property real tickLengthUnlit: 12
    readonly property real tickLengthLit: 20
    readonly property real turnIndicatorMaxLength: 28
    readonly property real tickWidth: 2.4
    readonly property real completionRingThickness: 15

    property string frameSource: ""
    property real headYaw: 0.0
    property real headPitch: 0.0
    property bool faceDetected: false
    property var capturedPoses: []
    property bool centerCaptured: false
    property bool allCaptured: false
    property string promptText: "Starting camera..."
    property bool savedOk: false

    readonly property real turnMagnitude: Math.min(1.0, Math.sqrt(headYaw * headYaw + headPitch * headPitch) / 22.0)
    readonly property real headAngleDeg: {
        if (Math.abs(headYaw) < 0.01 && Math.abs(headPitch) < 0.01) return 0.0;
        var rad = Math.atan2(headYaw, headPitch);
        var deg = rad * 180.0 / Math.PI;
        if (deg < 0) deg += 360.0;
        return deg;
    }

    function sectorPoseForIndex(sectorIdx) {
        switch (sectorIdx) {
        case 0: return "top";
        case 1: return "topRight";
        case 2: return "right";
        case 3: return "bottomRight";
        case 4: return "bottom";
        case 5: return "bottomLeft";
        case 6: return "left";
        case 7: return "topLeft";
        default: return "center";
        }
    }

    function isPoseCaptured(poseName) {
        return capturedPoses && capturedPoses.indexOf(poseName) !== -1;
    }

    function angleDiffDeg(a, b) {
        var d = Math.abs(a - b) % 360.0;
        return d > 180.0 ? 360.0 - d : d;
    }

    function resetState() {
        frameSource = "";
        headYaw = 0.0;
        headPitch = 0.0;
        faceDetected = false;
        capturedPoses = [];
        centerCaptured = false;
        allCaptured = false;
        savedOk = false;
        promptText = "Look Center";
    }

    onActiveChanged: {
        if (active) {
            resetState();
            enrollProc.running = true;
        } else {
            if (enrollProc.running) {
                enrollProc.write(JSON.stringify({ cmd: "stop" }) + "\n");
                enrollProc.running = false;
            }
            doneCloseTimer.stop();
        }
    }

    Timer {
        id: doneCloseTimer
        interval: 1250
        onTriggered: {
            root.enrollCompleted();
            root.closeRequested();
        }
    }

    Process {
        id: enrollProc
        running: false
        readonly property string repoDir: decodeURIComponent(String(Quickshell.shellDir).replace(/^file:\/\//, ""))
        workingDirectory: repoDir
        command: [repoDir + "/.venv/bin/python", "-m", "backend.glance_cli", "enroll-stdio", root.identityName]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var msg = JSON.parse(line);
                    if (msg.event === "error") {
                        root.promptText = msg.message || "Camera unavailable";
                        return;
                    }
                    if (msg.event === "frame") {
                        if (msg.frame) root.frameSource = "data:image/jpeg;base64," + msg.frame;
                        root.faceDetected = !!msg.faceDetected;
                        root.headYaw = Number(msg.yaw || 0);
                        root.headPitch = Number(msg.pitch || 0);
                        root.capturedPoses = msg.capturedPoses || [];
                        root.centerCaptured = !!msg.centerCaptured;
                        root.allCaptured = !!msg.allCaptured;
                        root.promptText = msg.promptText || "";
                        root.savedOk = !!msg.savedOk;
                        if (root.savedOk && !doneCloseTimer.running) {
                            doneCloseTimer.start();
                        }
                    }
                } catch (e) {}
            }
        }
    }

    // Close button (top-right inside expanded notch)
    Rectangle {
        width: 26
        height: 26
        radius: 13
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 10
        anchors.rightMargin: 10
        color: closeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)

        Shape {
            anchors.centerIn: parent
            width: 10
            height: 10
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: root.colTextSecondary
                strokeWidth: 1.8
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"
                startX: 1.5; startY: 1.5
                PathLine { x: 8.5; y: 8.5 }
            }
            ShapePath {
                strokeColor: root.colTextSecondary
                strokeWidth: 1.8
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"
                startX: 8.5; startY: 1.5
                PathLine { x: 1.5; y: 8.5 }
            }
        }
        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.closeRequested()
        }
    }

    // Main circular ring + camera preview container
    Item {
        id: ringStage
        width: root.ringOuterDiameter + 32
        height: root.ringOuterDiameter + 32
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 32

        Item {
            id: cameraCircle
            width: root.cameraDiameter
            height: root.cameraDiameter
            anchors.centerIn: parent

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: root.colSurface
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.08)
            }

            Item {
                id: camPair
                anchors.fill: parent
                visible: false
                layer.enabled: true
                property bool useA: true

                Image {
                    id: camImageA
                    anchors.fill: parent
                    cache: false
                    asynchronous: false
                    fillMode: Image.PreserveAspectCrop
                    z: camPair.useA ? 2 : 1
                    onStatusChanged: if (status === Image.Ready) camPair.useA = true
                }
                Image {
                    id: camImageB
                    anchors.fill: parent
                    cache: false
                    asynchronous: false
                    fillMode: Image.PreserveAspectCrop
                    z: camPair.useA ? 1 : 2
                    onStatusChanged: if (status === Image.Ready) camPair.useA = false
                }
            }

            Connections {
                target: root
                function onFrameSourceChanged() {
                    if (!root.frameSource) return;
                    if (camPair.useA) camImageB.source = root.frameSource;
                    else camImageA.source = root.frameSource;
                }
            }

            Rectangle {
                id: camMask
                anchors.fill: parent
                radius: width / 2
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: parent
                source: camPair
                maskEnabled: true
                maskSource: camMask
                visible: root.frameSource !== "" && !root.allCaptured
            }

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Qt.rgba(0, 0, 0, 0.72)
                opacity: root.allCaptured ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            }
        }

        // Placeholder ring before center capture
        Rectangle {
            anchors.centerIn: parent
            width: root.ringOuterDiameter - 6
            height: root.ringOuterDiameter - 6
            radius: width / 2
            color: "transparent"
            border.width: 3
            border.color: root.faceDetected ? root.colAccent : root.colPlaceholder
            opacity: (!root.centerCaptured && !root.allCaptured) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        // 80-tick radial enrollment ring
        Item {
            anchors.centerIn: parent
            width: root.ringOuterDiameter
            height: root.ringOuterDiameter
            opacity: (root.centerCaptured && !root.allCaptured) ? 1.0 : 0.0
            scale: root.centerCaptured ? 1.0 : 0.88
            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            Behavior on scale { SpringAnimation { spring: 3.6; damping: 0.52 } }

            Repeater {
                model: root.tickCount
                delegate: Item {
                    id: tickSlot
                    required property int index
                    readonly property real tickAngleDeg: index * (360.0 / root.tickCount)
                    readonly property int sectorIdx: Math.floor(((tickAngleDeg + 22.5) % 360.0) / 45.0)
                    readonly property string sectorPose: root.sectorPoseForIndex(sectorIdx)
                    readonly property bool sectorDone: root.isPoseCaptured(sectorPose)
                    readonly property real angDiff: root.angleDiffDeg(tickAngleDeg, root.headAngleDeg)
                    readonly property real turnProximity: root.turnMagnitude > 0.22
                            ? Math.max(0.0, 1.0 - (angDiff / 34.0)) * root.turnMagnitude
                            : 0.0
                    readonly property real targetLength: sectorDone
                            ? root.tickLengthLit
                            : (root.tickLengthUnlit + turnProximity * (root.turnIndicatorMaxLength - root.tickLengthUnlit))

                    width: root.tickWidth
                    height: root.ringOuterDiameter + 24
                    anchors.centerIn: parent
                    rotation: tickAngleDeg

                    Rectangle {
                        width: root.tickWidth
                        height: tickSlot.targetLength
                        radius: width / 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: (parent.height / 2) - (root.ringOuterDiameter / 2) - height + root.tickLengthUnlit
                        color: tickSlot.sectorDone
                               ? root.colGranted
                               : (tickSlot.turnProximity > 0.35 ? root.colAccent : root.colPlaceholder)
                        Behavior on height { SpringAnimation { spring: 5.0; damping: 0.48 } }
                        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }

        // Completion solid green ring
        Rectangle {
            anchors.centerIn: parent
            width: root.ringOuterDiameter + 6
            height: root.ringOuterDiameter + 6
            radius: width / 2
            color: "transparent"
            border.width: root.completionRingThickness
            border.color: root.colGranted
            opacity: root.allCaptured ? 1.0 : 0.0
            scale: root.allCaptured ? 1.0 : 0.85
            Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            Behavior on scale { SpringAnimation { spring: 3.4; damping: 0.45 } }
        }

        // Animated Checkmark
        Item {
            id: checkmarkWrap
            width: 88
            height: 74
            anchors.centerIn: parent
            opacity: root.allCaptured ? 1.0 : 0.0
            scale: root.allCaptured ? 1.0 : 0.55
            property real drawProgress: root.allCaptured ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on scale { SpringAnimation { spring: 3.8; damping: 0.44 } }
            Behavior on drawProgress {
                NumberAnimation {
                    duration: 320
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.65, 0.0, 0.35, 1.0, 1.0, 1.0]
                }
            }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: root.colGranted
                    strokeWidth: 10
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    fillColor: "transparent"
                    startX: 0.16 * 88
                    startY: 0.52 * 74
                    PathLine {
                        x: (0.16 + (0.40 - 0.16) * (checkmarkWrap.drawProgress <= 0.38 ? (checkmarkWrap.drawProgress / 0.38) : 1.0)) * 88
                        y: (0.52 + (0.78 - 0.52) * (checkmarkWrap.drawProgress <= 0.38 ? (checkmarkWrap.drawProgress / 0.38) : 1.0)) * 74
                    }
                    PathLine {
                        x: checkmarkWrap.drawProgress > 0.38
                           ? (0.40 + (0.86 - 0.40) * ((checkmarkWrap.drawProgress - 0.38) / 0.62)) * 88
                           : 0.40 * 88
                        y: checkmarkWrap.drawProgress > 0.38
                           ? (0.78 + (0.22 - 0.78) * ((checkmarkWrap.drawProgress - 0.38) / 0.62)) * 74
                           : 0.78 * 74
                    }
                }
            }
        }
    }

    // Prompt & angle progress under the ring inside expanded notch
    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        anchors.bottomMargin: 18
        spacing: 4

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.allCaptured
                  ? (root.savedOk ? "Face ID Enrolled & Encrypted" : "Enrollment Complete")
                  : root.promptText
            color: root.allCaptured ? root.colGranted : root.colTextPrimary
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.capturedPoses.length + " / 9 angles captured"
            color: root.colTextSecondary
            font.pixelSize: 12
            font.weight: Font.Medium
        }
    }
}
