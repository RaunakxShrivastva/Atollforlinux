import QtQuick

Item {
    id: root
    property string state: "scanning"   // "idle" | "scanning" | "matched" | "nomatch"
    property color baseColor: Qt.rgba(1, 1, 1, 0.24)
    property color scanColor: "#FFFFFF" // Crisp white during scanning; red reserved for no-match
    property color matchColor: "#30D158"
    property color errorColor: "#FF453A"

    property real phase: 0.0
    property real matchFill: 0.0
    property var ridges: []

    function arcPts(cx, cy, rx, ry, deg0, deg1, steps) {
        var pts = [];
        var a0 = deg0 * Math.PI / 180;
        var a1 = deg1 * Math.PI / 180;
        for (var i = 0; i <= steps; i++) {
            var a = a0 + (a1 - a0) * (i / steps);
            pts.push([cx + rx * Math.cos(a), cy + ry * Math.sin(a)]);
        }
        return pts;
    }

    function cubicPts(p0, p1, p2, p3, steps) {
        var pts = [];
        for (var i = 0; i <= steps; i++) {
            var t = i / steps;
            var mt = 1 - t;
            var x = mt * mt * mt * p0[0] + 3 * mt * mt * t * p1[0] + 3 * mt * t * t * p2[0] + t * t * t * p3[0];
            var y = mt * mt * mt * p0[1] + 3 * mt * mt * t * p1[1] + 3 * mt * t * t * p2[1] + t * t * t * p3[1];
            pts.push([x, y]);
        }
        return pts;
    }

    function smooth01(x) {
        var t = Math.max(0, Math.min(1, x));
        return t * t * (3 - 2 * t);
    }

    function buildRidges() {
        // Coordinates in 0..100 space matching Apple's Touch ID ridge layout
        var list = [];
        // 1. Topmost cap arc
        list.push({ pts: arcPts(51, 51, 38, 38, -126, -54, 18), delay: 0.00 });
        // 2. Second outer arch (left-top + right-side)
        list.push({ pts: arcPts(50, 52, 33, 33, -158, -76, 20), delay: 0.03 });
        list.push({ pts: arcPts(50, 52, 33, 33, -60, 18, 20), delay: 0.05 });
        // 3. Left outer tail
        list.push({ pts: cubicPts([18, 46], [16, 56], [19, 63], [14, 70], 14), delay: 0.07 });
        // 4. Third continuous arch (left -> top -> right)
        list.push({ pts: arcPts(50, 53, 27, 27, -214, 24, 34), delay: 0.04 });
        // 5. Lower-right outer vertical segment
        list.push({ pts: cubicPts([76, 62], [77, 70], [76, 76], [74, 82], 12), delay: 0.09 });
        // 6. Fourth arch (sweeping from bottom-left over top to lower-right)
        list.push({ pts: arcPts(50, 54, 21, 21, -226, 38, 34), delay: 0.06 });
        // 7. Lower-left inner tail
        list.push({ pts: cubicPts([22, 74], [27, 70], [29, 64], [29, 57], 12), delay: 0.10 });
        // 8. Fifth arch (left-upper + right-upper)
        list.push({ pts: arcPts(50, 55, 15.5, 15.5, -195, -92, 18), delay: 0.08 });
        list.push({ pts: arcPts(50, 55, 15.5, 15.5, -52, 46, 18), delay: 0.10 });
        // 9. Lower-left curved stem
        list.push({ pts: cubicPts([29, 82], [35, 75], [36, 66], [35, 58], 14), delay: 0.11 });
        // 10. Lower-right curved stem
        list.push({ pts: cubicPts([63, 86], [68, 78], [69, 69], [66, 60], 14), delay: 0.12 });
        // 11. Core arch (horseshoe)
        list.push({ pts: cubicPts([36, 86], [42, 77], [42, 67], [42, 57], 12)
            .concat(arcPts(50, 57, 8, 8, -176, 0, 14))
            .concat(cubicPts([58, 57], [59, 69], [57, 79], [52, 88], 12)), delay: 0.02 });
        // 12. Center vertical stem inside core
        list.push({ pts: cubicPts([50, 59], [51, 69], [49, 78], [44, 87], 14), delay: 0.07 });
        // 13. Bottom-left short ridge
        list.push({ pts: cubicPts([20, 62], [22, 66], [20, 71], [17, 75], 10), delay: 0.13 });
        // 14. Bottom-right short ridge
        list.push({ pts: cubicPts([56, 88], [61, 82], [63, 74], [62, 67], 12), delay: 0.14 });
        ridges = list;
    }

    Component.onCompleted: {
        buildRidges();
        canvas.requestPaint();
    }

    onStateChanged: {
        if (state === "matched") {
            matchAnim.restart();
        } else {
            matchAnim.stop();
            matchFill = 0.0;
        }
        canvas.requestPaint();
    }

    SequentialAnimation {
        running: root.state === "scanning" && root.visible
        loops: Animation.Infinite
        NumberAnimation {
            target: root
            property: "phase"
            from: 0.0
            to: 1.0
            duration: 1850
            easing.type: Easing.Linear
        }
    }

    NumberAnimation {
        id: matchAnim
        target: root
        property: "matchFill"
        from: 0.25
        to: 1.0
        duration: 240
        easing.type: Easing.OutCubic
    }

    onPhaseChanged: canvas.requestPaint()
    onMatchFillChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        function drawSlice(ctx, pts, t0, t1) {
            if (t1 <= t0 + 0.002 || pts.length < 2) return;
            var n = pts.length - 1;
            var f0 = t0 * n;
            var f1 = t1 * n;
            var i0 = Math.floor(f0);
            var i1 = Math.min(n, Math.ceil(f1));
            ctx.beginPath();
            // Interpolate start point
            var sFrac = f0 - i0;
            var pStart = (i0 < n)
                ? [pts[i0][0] + (pts[i0 + 1][0] - pts[i0][0]) * sFrac,
                   pts[i0][1] + (pts[i0 + 1][1] - pts[i0][1]) * sFrac]
                : pts[n];
            ctx.moveTo(pStart[0], pStart[1]);

            for (var i = i0 + 1; i < i1; i++) {
                ctx.lineTo(pts[i][0], pts[i][1]);
            }

            // Interpolate end point
            var eIdx = Math.max(0, i1 - 1);
            var eFrac = f1 - eIdx;
            var pEnd = (eIdx < n)
                ? [pts[eIdx][0] + (pts[eIdx + 1][0] - pts[eIdx][0]) * eFrac,
                   pts[eIdx][1] + (pts[eIdx + 1][1] - pts[eIdx][1]) * eFrac]
                : pts[n];
            ctx.lineTo(pEnd[0], pEnd[1]);
            ctx.stroke();
        }

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0) return;

            var sc = Math.min(width, height) / 100.0;
            ctx.save();
            ctx.translate((width - 100 * sc) / 2, (height - 100 * sc) / 2);
            ctx.scale(sc, sc);
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.lineWidth = 3.5;

            var list = root.ridges;
            // 1. Dim base ridges (always visible)
            ctx.strokeStyle = root.state === "matched"
                ? Qt.rgba(root.matchColor.r, root.matchColor.g, root.matchColor.b, 0.24)
                : (root.state === "nomatch"
                    ? Qt.rgba(root.errorColor.r, root.errorColor.g, root.errorColor.b, 0.28)
                    : root.baseColor);
            for (var i = 0; i < list.length; i++) {
                drawSlice(ctx, list[i].pts, 0, 1);
            }

            // 2. Animated active ridges
            if (root.state === "scanning") {
                ctx.strokeStyle = root.scanColor;
                var p = root.phase;
                for (var j = 0; j < list.length; j++) {
                    var d = list[j].delay;
                    var t0 = 0.0;
                    var t1 = 0.0;
                    if (p < 0.44) {
                        // Draw-on phase
                        t1 = root.smooth01((p - d) / 0.28);
                    } else if (p < 0.56) {
                        // Hold lit
                        t1 = 1.0;
                    } else if (p < 0.94) {
                        // Erase from start along path
                        t0 = root.smooth01((p - 0.56 - d) / 0.26);
                        t1 = 1.0;
                    }
                    if (t1 > t0 + 0.002) {
                        drawSlice(ctx, list[j].pts, t0, t1);
                    }
                }
            } else if (root.state === "matched") {
                ctx.strokeStyle = root.matchColor;
                for (var k = 0; k < list.length; k++) {
                    drawSlice(ctx, list[k].pts, 0, root.matchFill);
                }
            } else if (root.state === "nomatch") {
                ctx.strokeStyle = root.errorColor;
                for (var m = 0; m < list.length; m++) {
                    drawSlice(ctx, list[m].pts, 0, 1);
                }
            }

            ctx.restore();
        }
    }
}
