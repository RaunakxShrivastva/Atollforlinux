import QtQuick

Item {
    id: root

    property bool isPlaying: true
    property int barCount: 4
    property real barWidth: 2.5
    property real barHeight: 14
    property real barSpacing: 2.1
    property color tint: "#ffffff"

    implicitWidth: barCount * barWidth + (barCount - 1) * barSpacing
    implicitHeight: barHeight

    // Continuous wave driver
    Timer {
        id: stepTimer
        interval: 32
        running: root.isPlaying && root.visible
        repeat: true
        onTriggered: {
            animPhase += 0.12;
            canvas.requestPaint();
        }
    }

    property real animPhase: 0.0

    Canvas {
        id: canvas
        anchors.fill: parent
        renderTarget: Canvas.FramebufferObject

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();

            var count = root.barCount;
            var w = root.barWidth;
            var spacing = root.barSpacing;
            var h = root.barHeight;
            var r = w / 2;

            ctx.fillStyle = root.tint.toString();

            for (var i = 0; i < count; ++i) {
                var x = i * (w + spacing);
                var bh = 2.5;

                if (root.isPlaying) {
                    // Authentic harmonic wave equation matching Vorssaint NotchEqualizerBars
                    var s1 = Math.sin(root.animPhase * 1.8 + i * 1.4);
                    var s2 = Math.cos(root.animPhase * 2.6 - i * 0.9);
                    var norm = (s1 * 0.6 + s2 * 0.4 + 1.0) / 2.0;
                    norm = Math.max(0.15, Math.min(1.0, norm));
                    bh = 2.5 + norm * (h - 2.5);
                }

                var y = h - bh;

                // Continuous rounded bar pill
                ctx.beginPath();
                ctx.roundRect(x, y, w, bh, [r, r, r, r]);
                ctx.fill();
            }
        }
    }
}
