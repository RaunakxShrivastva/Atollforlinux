import QtQuick

Item {
    id: root

    property real value: 18.0
    property int minValue: 1
    property int maxValue: 720 // Up to 12 hours (never stuck at 120m)
    signal userChanged(int minute)

    implicitHeight: 74
    implicitWidth: 320

    readonly property real spacing: 14.0

    Canvas {
        id: canvas
        anchors.fill: parent
        renderTarget: Canvas.FramebufferObject

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();

            var w = width;
            var h = height;
            var midX = w / 2;
            var rulerTop = 26;
            var rulerBottom = h - 14;

            // Visible range of minutes
            var minVisible = Math.max(root.minValue, Math.floor(root.value - (midX / spacing) - 2));
            var maxVisible = Math.min(root.maxValue, Math.ceil(root.value + (midX / spacing) + 2));

            for (var m = minVisible; m <= maxVisible; ++m) {
                var x = midX + (m - root.value) * spacing;
                if (x < -20 || x > w + 20) continue;

                var dist = Math.abs(x - midX);
                // Fish-eye lens magnification curve (85px bell radius)
                var magnify = Math.max(0.0, 1.0 - (dist / 85.0));
                // Smooth cosine bell curve
                var bell = Math.cos(dist / 85.0 * Math.PI * 0.5);
                if (dist > 85.0) bell = 0.0;

                var isMajor = (m % 5 === 0);
                var edgeFade = Math.max(0.0, Math.min(1.0, Math.min(x, w - x) / 36.0));

                // 1. Draw Minute Labels (multiples of 5)
                if (isMajor) {
                    var fontSize = Math.round(11 + bell * 4);
                    ctx.font = "bold " + fontSize + "px sans-serif";
                    ctx.textAlign = "center";
                    ctx.textBaseline = "top";
                    var textAlpha = edgeFade * (0.50 + bell * 0.50);
                    ctx.fillStyle = "rgba(255, 159, 10, " + textAlpha + ")";
                    ctx.fillText(String(m), x, 2 + (1.0 - bell) * 2);
                }

                // 2. Draw Vertical Ticks with height magnification
                var baseH = isMajor ? 24 : 14;
                var tickH = baseH + bell * 14;
                var tickW = isMajor ? (2.0 + bell * 1.5) : (1.2 + bell * 1.0);

                var tickAlpha = edgeFade * (isMajor ? (0.60 + bell * 0.40) : (0.25 + bell * 0.55));
                ctx.fillStyle = "rgba(255, 159, 10, " + tickAlpha + ")";

                var tickY = rulerBottom - tickH;
                ctx.beginPath();
                // Rounded top tick cap
                var r = tickW / 2;
                ctx.rect(x - r, tickY, tickW, tickH);
                ctx.fill();
            }

            // 3. Center Target Needle (▲)
            ctx.fillStyle = "#ff9f0a";
            ctx.beginPath();
            ctx.moveTo(midX, h - 16);
            ctx.lineTo(midX - 5, h - 4);
            ctx.lineTo(midX + 5, h - 4);
            ctx.closePath();
            ctx.fill();
        }
    }

    MouseArea {
        id: dragArea
        anchors.fill: parent
        preventStealing: true
        cursorShape: Qt.SizeHorCursor
        property real lastX: 0
        property bool isDragging: false
        property real dragAccumulator: root.value

        onPressed: function(mouse) {
            lastX = mouse.x;
            dragAccumulator = root.value;
            isDragging = true;
        }

        onPositionChanged: function(mouse) {
            if (pressed && isDragging) {
                var dx = mouse.x - lastX;
                lastX = mouse.x;
                var speedMult = Math.abs(dx) > 12 ? 1.4 : 1.0;
                dragAccumulator -= (dx * speedMult / root.spacing);
                dragAccumulator = Math.max(root.minValue, Math.min(root.maxValue, dragAccumulator));
                root.value = dragAccumulator;
                canvas.requestPaint();
                root.userChanged(Math.round(dragAccumulator));
            }
        }

        onReleased: {
            isDragging = false;
            // Snap to nearest integer minute
            dragAccumulator = Math.round(dragAccumulator);
            root.value = dragAccumulator;
            canvas.requestPaint();
            root.userChanged(Math.round(root.value));
        }

        onCanceled: {
            isDragging = false;
            canvas.requestPaint();
        }

        onClicked: function(mouse) {
            var midX = width / 2;
            var targetM = root.value + (mouse.x - midX) / root.spacing;
            targetM = Math.max(root.minValue, Math.min(root.maxValue, Math.round(targetM)));
            dragAccumulator = targetM;
            root.value = targetM;
            canvas.requestPaint();
            root.userChanged(Math.round(targetM));
        }

        onWheel: function(wheel) {
            // Scrolling up increases, scrolling down decreases
            var delta = wheel.angleDelta.y > 0 ? 1 : -1;
            var step = (wheel.modifiers & Qt.ShiftModifier) ? 5 : 1;
            var nextVal = Math.round(root.value) + (delta * step);
            nextVal = Math.max(root.minValue, Math.min(root.maxValue, nextVal));
            dragAccumulator = nextVal;
            root.value = nextVal;
            canvas.requestPaint();
            root.userChanged(Math.round(root.value));
        }
    }

    onValueChanged: {
        if (!dragArea.isDragging) {
            dragArea.dragAccumulator = root.value;
        }
        canvas.requestPaint();
    }
}
