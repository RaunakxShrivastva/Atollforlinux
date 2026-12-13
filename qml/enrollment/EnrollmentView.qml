import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: root
    implicitWidth: 320
    implicitHeight: 364
    width: implicitWidth
    height: implicitHeight

    // Expected context or bound controller (EnrollmentController from backend/enrollment.py)
    property var controller: typeof enrollCtrl !== "undefined" ? enrollCtrl : null

    signal closeRequested()

    readonly property color colBgPanel: "#000000"
    readonly property color colSurface: "#1E1E1E"
    readonly property color colSurfaceRaised: "#323232"
    readonly property color colPlaceholder: "#2F2F2F"
    readonly property color colAccent: "#3499FF"
    readonly property color colGranted: "#30D158"
    readonly property color colDenied: "#FF453A"
    readonly property color colTextPrimary: "#FFFFFF"
    readonly property color colTextSecondary: "#949494"

    readonly property real cameraDiameter: 185
    readonly property real ringOuterDiameter: 200
    readonly property int tickCount: 80
    readonly property int ticksPerSector: 10
    readonly property real tickLengthUnlit: 12
    readonly property real tickLengthLit: 20
    readonly property real turnIndicatorMaxLength: 28
    readonly property real tickWidth: 2.4
    readonly property real completionRingThickness: 15

    readonly property bool useDummy: controller ? controller.useDummySliders : false
    readonly property real headYaw: controller ? controller.headYaw : 0.0
    readonly property real headPitch: controller ? controller.headPitch : 0.0
    readonly property int frameSeq: controller ? controller.frameSeq : 0
    readonly property bool faceDetected: controller ? controller.faceDetected : false
    readonly property var capturedPoses: controller ? controller.capturedPoses : []
    readonly property bool centerCaptured: controller ? controller.centerCaptured : false
    readonly property bool allCaptured: controller ? controller.allCaptured : false
    readonly property string activeZone: controller ? controller.activeZone : "center"
    readonly property string promptText: controller ? controller.promptText : "Position your face inside the circle"
    readonly property bool savedOk: controller ? controller.savedOk : false

    // Compass angle (0 = top, clockwise) from headYaw / headPitch
    readonly property real turnMagnitude: Math.min(1.0, Math.sqrt(headYaw * headYaw + headPitch * headPitch) / 22.0)
    readonly property real headAngleDeg: {
        if (Math.abs(headYaw) < 0.01 && Math.abs(headPitch) < 0.01)
            return 0.0;
        // yaw > 0 -> right (90 deg), pitch > 0 -> up (0 deg)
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

    // Background panel (Glance EnrollStepView: 320x364, #000000, radius 36)
    Rectangle {
        id: panel
        anchors.fill: parent
        radius: 36
        color: root.colBgPanel
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)

        // Subtle top-right close button (28x28) with vector X
        Rectangle {
            id: closeBtn
            width: 28
            height: 28
            radius: 14
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 16
            anchors.rightMargin: 16
            color: closeMouse.pressed ? Qt.rgba(1, 1, 1, 0.22)
                 : closeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14)
                 : Qt.rgba(1, 1, 1, 0.08)

            Behavior on color {
                ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Shape {
                anchors.centerIn: parent
                width: 12
                height: 12
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: root.colTextSecondary
                    strokeWidth: 1.8
                    capStyle: ShapePath.RoundCap
                    fillColor: "transparent"
                    startX: 2; startY: 2
                    PathLine { x: 10; y: 10 }
                }
                ShapePath {
                    strokeColor: root.colTextSecondary
                    strokeWidth: 1.8
                    capStyle: ShapePath.RoundCap
                    fillColor: "transparent"
                    startX: 10; startY: 2
                    PathLine { x: 2; y: 10 }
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
            anchors.topMargin: 42

            // Circular camera preview (185x185)
            Item {
                id: cameraCircle
                width: root.cameraDiameter
                height: root.cameraDiameter
                anchors.centerIn: parent

                // Dark fallback / dummy mode background
                Rectangle {
                    id: cameraBg
                    anchors.fill: parent
                    radius: width / 2
                    color: root.colSurface
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.08)
                }

                // Live camera feed via CameraImageProvider ("glancecam")
                Image {
                    id: camImage
                    anchors.fill: parent
                    visible: false
                    cache: false
                    asynchronous: false
                    fillMode: Image.PreserveAspectCrop
                    source: (!root.useDummy && root.frameSeq > 0)
                            ? ("image://glancecam/frame?" + root.frameSeq)
                            : ""
                }

                // Circular mask for live camera
                Rectangle {
                    id: camMask
                    anchors.fill: parent
                    radius: width / 2
                    visible: false
                    layer.enabled: true
                }

                MultiEffect {
                    anchors.fill: parent
                    source: camImage
                    maskEnabled: true
                    maskSource: camMask
                    visible: !root.useDummy && root.frameSeq > 0 && !root.allCaptured
                }

                // Dummy mode / no-frame indicator (vector head reticle, zero emojis)
                Item {
                    anchors.fill: parent
                    visible: (root.useDummy || root.frameSeq === 0) && !root.allCaptured

                    // Subtle grid lines
                    Shape {
                        anchors.fill: parent
                        opacity: 0.25
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: root.colTextSecondary
                            strokeWidth: 1
                            fillColor: "transparent"
                            startX: cameraCircle.width / 2; startY: 20
                            PathLine { x: cameraCircle.width / 2; y: cameraCircle.height - 20 }
                        }
                        ShapePath {
                            strokeColor: root.colTextSecondary
                            strokeWidth: 1
                            fillColor: "transparent"
                            startX: 20; startY: cameraCircle.height / 2
                            PathLine { x: cameraCircle.width - 20; y: cameraCircle.height / 2 }
                        }
                    }

                    // Moving virtual head-pose indicator dot in dummy mode
                    Rectangle {
                        id: dummyDot
                        width: 24
                        height: 24
                        radius: 12
                        color: root.activeZone === "center" ? root.colGranted : root.colAccent
                        border.width: 2
                        border.color: "#FFFFFF"
                        x: (cameraCircle.width - width) / 2 + Math.max(-58, Math.min(58, root.headYaw * 2.2))
                        y: (cameraCircle.height - height) / 2 - Math.max(-58, Math.min(58, root.headPitch * 2.2))

                        Behavior on x { SpringAnimation { spring: 4.5; damping: 0.45 } }
                        Behavior on y { SpringAnimation { spring: 4.5; damping: 0.45 } }
                        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }
                }

                // Dark scrim on completion so checkmark pops cleanly
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.rgba(0, 0, 0, 0.72)
                    opacity: root.allCaptured ? 1.0 : 0.0
                    Behavior on opacity {
                        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                    }
                }
            }

            // Placeholder ring (#2F2F2F) before center is captured
            Rectangle {
                anchors.centerIn: parent
                width: root.ringOuterDiameter - 6
                height: root.ringOuterDiameter - 6
                radius: width / 2
                color: "transparent"
                border.width: 3
                border.color: root.faceDetected ? root.colAccent : root.colPlaceholder
                opacity: (!root.centerCaptured && !root.allCaptured) ? 1.0 : 0.0
                scale: (!root.centerCaptured && !root.allCaptured) ? 1.0 : 0.94

                Behavior on opacity {
                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    SpringAnimation { spring: 4.0; damping: 0.55 }
                }
                Behavior on border.color {
                    ColorAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            // 80-tick radial enrollment ring (revealed after centerCaptured)
            Item {
                id: tickRing
                anchors.centerIn: parent
                width: root.ringOuterDiameter
                height: root.ringOuterDiameter
                opacity: (root.centerCaptured && !root.allCaptured) ? 1.0 : 0.0
                scale: root.centerCaptured ? 1.0 : 0.88

                Behavior on opacity {
                    NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    SpringAnimation { spring: 3.6; damping: 0.52 }
                }

                Repeater {
                    model: root.tickCount
                    delegate: Item {
                        id: tickSlot
                        required property int index

                        // Tick angle in compass degrees (0 = top, clockwise)
                        readonly property real tickAngleDeg: index * (360.0 / root.tickCount)
                        // Sector index 0..7 centered on 0, 45, 90, ..., 315
                        readonly property int sectorIdx: Math.floor(((tickAngleDeg + 22.5) % 360.0) / 45.0)
                        readonly property string sectorPose: root.sectorPoseForIndex(sectorIdx)
                        readonly property bool sectorDone: root.isPoseCaptured(sectorPose)

                        // Directional head-turn proximity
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
                            id: tickBar
                            width: root.tickWidth
                            height: tickSlot.targetLength
                            radius: width / 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            // Anchor inner edge at ring radius (100px from center)
                            y: (parent.height / 2) - (root.ringOuterDiameter / 2) - height + root.tickLengthUnlit

                            color: tickSlot.sectorDone
                                   ? root.colGranted
                                   : (tickSlot.turnProximity > 0.35 ? root.colAccent : root.colPlaceholder)

                            Behavior on height {
                                SpringAnimation {
                                    spring: 5.0
                                    damping: 0.48
                                }
                            }
                            Behavior on color {
                                ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                }
            }

            // Completion solid green ring (allCaptured)
            Rectangle {
                id: completionRing
                anchors.centerIn: parent
                width: root.ringOuterDiameter + 6
                height: root.ringOuterDiameter + 6
                radius: width / 2
                color: "transparent"
                border.width: root.completionRingThickness
                border.color: root.colGranted
                opacity: root.allCaptured ? 1.0 : 0.0
                scale: root.allCaptured ? 1.0 : 0.85

                Behavior on opacity {
                    NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    SpringAnimation { spring: 3.4; damping: 0.45 }
                }
            }

            // AnimatedCheckmark (Glance AnimatedCheckmark.swift: 88x74, strokeWidth 10)
            // Path normalized: (0.16, 0.52) -> (0.40, 0.78) -> (0.86, 0.22)
            Item {
                id: checkmarkWrap
                width: 88
                height: 74
                anchors.centerIn: parent
                opacity: root.allCaptured ? 1.0 : 0.0
                scale: root.allCaptured ? 1.0 : 0.55

                property real drawProgress: root.allCaptured ? 1.0 : 0.0

                Behavior on opacity {
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    SpringAnimation { spring: 3.8; damping: 0.44 }
                }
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

        // Bottom prompt & progress counter
        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            anchors.bottomMargin: 26
            spacing: 6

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
                font.family: "Inter"
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.allCaptured
                      ? "9 / 9 angles saved"
                      : (root.capturedPoses.length + " / 9 angles captured")
                color: root.colTextSecondary
                font.pixelSize: 12
                font.weight: Font.Medium
                font.family: "Inter"
            }
        }
    }
}
