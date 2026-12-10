import QtQuick
import QtQuick.Shapes

Item {
    id: root

    property bool attached: true
    property real radius: 28
    property real shoulder: attached ? Math.min(14, Math.max(6, root.height * 0.19)) : 0
    property color fillColor: Qt.rgba(0.07, 0.07, 0.09, 0.94)
    property color strokeColor: "transparent"
    property real strokeWidth: 0

    // Tangent constant for continuous cubic bezier curvature (matches Swift NotchShape)
    readonly property real tangent: 0.55228475

    // In notch mode, bottom radius is bounded
    readonly property real bottomRadius: Math.min(root.radius, root.height / 2, (root.width - root.shoulder * 2) / 2)

    // 1. NOTCH SHAPE (Hugs top screen edge with outward shoulder wings)
    Shape {
        id: notchShape
        anchors.fill: parent
        visible: root.attached
        antialiasing: true
        preferredRendererType: Shape.GeometryRenderer
        asynchronous: false

        // Fill Path (Full closed polygon hugging top edge)
        ShapePath {
            strokeColor: "transparent"
            strokeWidth: 0
            fillColor: root.fillColor
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap

            startX: 0
            startY: 0

            // Top line across screen bezel
            PathLine { x: root.width; y: 0 }

            // Right shoulder curve downward
            PathCubic {
                x: root.width - root.shoulder
                y: root.shoulder
                control1X: root.width - root.shoulder * root.tangent
                control1Y: 0
                control2X: root.width - root.shoulder
                control2Y: root.shoulder * (1.0 - root.tangent)
            }

            // Right side wall downward
            PathLine {
                x: root.width - root.shoulder
                y: root.height - root.bottomRadius
            }

            // Bottom-right rounded corner
            PathCubic {
                x: root.width - root.shoulder - root.bottomRadius
                y: root.height
                control1X: root.width - root.shoulder
                control1Y: root.height - root.bottomRadius * (1.0 - root.tangent)
                control2X: root.width - root.shoulder - root.bottomRadius * (1.0 - root.tangent)
                control2Y: root.height
            }

            // Bottom horizontal edge
            PathLine {
                x: root.shoulder + root.bottomRadius
                y: root.height
            }

            // Bottom-left rounded corner
            PathCubic {
                x: root.shoulder
                y: root.height - root.bottomRadius
                control1X: root.shoulder + root.bottomRadius * (1.0 - root.tangent)
                control1Y: root.height
                control2X: root.shoulder
                control2Y: root.height - root.bottomRadius * (1.0 - root.tangent)
            }

            // Left side wall upward
            PathLine {
                x: root.shoulder
                y: root.shoulder
            }

            // Left shoulder curve outward to top edge
            PathCubic {
                x: 0
                y: 0
                control1X: root.shoulder
                control1Y: root.shoulder * (1.0 - root.tangent)
                control2X: root.shoulder * root.tangent
                control2Y: 0
            }
        }

        // Outline Stroke Path (ONLY bottom and shoulders, NO top bezel line)
        ShapePath {
            strokeColor: root.strokeColor
            strokeWidth: root.strokeWidth
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap

            startX: root.width
            startY: 0

            // Right shoulder curve downward
            PathCubic {
                x: root.width - root.shoulder
                y: root.shoulder
                control1X: root.width - root.shoulder * root.tangent
                control1Y: 0
                control2X: root.width - root.shoulder
                control2Y: root.shoulder * (1.0 - root.tangent)
            }

            // Right side wall downward
            PathLine {
                x: root.width - root.shoulder
                y: root.height - root.bottomRadius
            }

            // Bottom-right rounded corner
            PathCubic {
                x: root.width - root.shoulder - root.bottomRadius
                y: root.height
                control1X: root.width - root.shoulder
                control1Y: root.height - root.bottomRadius * (1.0 - root.tangent)
                control2X: root.width - root.shoulder - root.bottomRadius * (1.0 - root.tangent)
                control2Y: root.height
            }

            // Bottom horizontal edge
            PathLine {
                x: root.shoulder + root.bottomRadius
                y: root.height
            }

            // Bottom-left rounded corner
            PathCubic {
                x: root.shoulder
                y: root.height - root.bottomRadius
                control1X: root.shoulder + root.bottomRadius * (1.0 - root.tangent)
                control1Y: root.height
                control2X: root.shoulder
                control2Y: root.height - root.bottomRadius * (1.0 - root.tangent)
            }

            // Left side wall upward
            PathLine {
                x: root.shoulder
                y: root.shoulder
            }

            // Left shoulder curve outward to top edge
            PathCubic {
                x: 0
                y: 0
                control1X: root.shoulder
                control1Y: root.shoulder * (1.0 - root.tangent)
                control2X: root.shoulder * root.tangent
                control2Y: 0
            }
        }
    }

    // 2. CAPSULE / PILL SHAPE (Free-floating continuous squircle)
    Shape {
        id: capsuleShape
        anchors.fill: parent
        visible: !root.attached
        antialiasing: true
        preferredRendererType: Shape.GeometryRenderer
        asynchronous: false

        ShapePath {
            strokeColor: root.strokeColor
            strokeWidth: root.strokeWidth
            fillColor: root.fillColor
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap

            startX: root.radius
            startY: 0

            // Top edge
            PathLine { x: root.width - root.radius; y: 0 }

            // Top-right corner
            PathCubic {
                x: root.width
                y: root.radius
                control1X: root.width - root.radius * (1.0 - root.tangent)
                control1Y: 0
                control2X: root.width
                control2Y: root.radius * (1.0 - root.tangent)
            }

            // Right edge
            PathLine { x: root.width; y: root.height - root.radius }

            // Bottom-right corner
            PathCubic {
                x: root.width - root.radius
                y: root.height
                control1X: root.width
                control1Y: root.height - root.radius * (1.0 - root.tangent)
                control2X: root.width - root.radius * (1.0 - root.tangent)
                control2Y: root.height
            }

            // Bottom edge
            PathLine { x: root.radius; y: root.height }

            // Bottom-left corner
            PathCubic {
                x: 0
                y: root.height - root.radius
                control1X: root.radius * (1.0 - root.tangent)
                control1Y: root.height
                control2X: 0
                control2Y: root.height - root.radius * (1.0 - root.tangent)
            }

            // Left edge
            PathLine { x: 0; y: root.radius }

            // Top-left corner
            PathCubic {
                x: root.radius
                y: 0
                control1X: 0
                control1Y: root.radius * (1.0 - root.tangent)
                control2X: root.radius * (1.0 - root.tangent)
                control2Y: 0
            }
        }
    }
}
