import QtQuick

CardWidget {
    id: root

    content: Component {
        Item {
            id: body
            anchors.fill: parent
            anchors.leftMargin: -16
            anchors.rightMargin: -16
            anchors.topMargin: -14
            anchors.bottomMargin: -14

            readonly property color fg: (parent && parent.ctx) ? parent.ctx.fg : "#ffffff"
            property real hourAngle: 0
            property real minuteAngle: 0
            property real secondAngle: 0

            function sync() {
                var d = new Date();
                var ms = d.getMilliseconds();
                var s = d.getSeconds() + ms / 1000;
                var m = d.getMinutes() + s / 60;
                var h = (d.getHours() % 12) + m / 60;
                hourAngle = h * 30;
                minuteAngle = m * 6;
                secondAngle = s * 6;
            }
            Component.onCompleted: sync()
            Timer { interval: 50; repeat: true; running: body.visible; onTriggered: body.sync() }

            Item {
                id: face
                anchors.fill: parent
                anchors.margins: Math.min(body.width, body.height) * 0.08

                Rectangle {
                    width: Math.min(parent.width, parent.height)
                    height: width
                    anchors.centerIn: parent
                    radius: width / 2
                    color: Qt.rgba(1, 1, 1, 0.20)
                }

                // 12 pill-shaped hour markers
                Canvas {
                    anchors.fill: parent
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.reset();
                        var cx = width / 2, cy = height / 2, r = Math.min(width, height) / 2;
                        var tickW = r * 0.020, tickLen = r * 0.09;
                        var outerR = r - tickW * 2, innerR = outerR - tickLen;
                        var lineW = (r * 0.0336) * 0.9 * 1.15 * 1.35;
                        var minuteLen = (outerR + innerR) / 2;
                        var hourLen = minuteLen * 0.65;
                        var lineLen = hourLen * 0.40 * 0.90 * 1.10;
                        var hw = lineW / 2;
                        ctx.fillStyle = Qt.rgba(1, 1, 1, 0.78);
                        ctx.save();
                        ctx.translate(cx, cy);
                        for (var i = 0; i < 12; i++) {
                            ctx.save();
                            ctx.rotate(i * 30 * Math.PI / 180);
                            var x = -hw, y = -outerR, w = lineW, h = lineLen;
                            ctx.beginPath();
                            ctx.moveTo(x + hw, y);
                            ctx.arcTo(x + w, y, x + w, y + h, hw);
                            ctx.arcTo(x + w, y + h, x, y + h, hw);
                            ctx.arcTo(x, y + h, x, y, hw);
                            ctx.arcTo(x, y, x + w, y, hw);
                            ctx.closePath();
                            ctx.fill();
                            ctx.restore();
                        }
                        ctx.restore();
                    }
                    onWidthChanged: requestPaint()
                }

                // Hands
                Canvas {
                    anchors.fill: parent
                    property real hA: body.hourAngle
                    property real mA: body.minuteAngle
                    property real sA: body.secondAngle
                    onSAChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.reset();
                        var cx = width / 2, cy = height / 2, r = Math.min(width, height) / 2;
                        var minuteLen = r * 0.84;
                        var hourLen = minuteLen * 0.62;
                        var secLen = r * 0.92;

                        function hand(deg, len, w, col, tail) {
                            ctx.save();
                            ctx.translate(cx, cy);
                            ctx.rotate(deg * Math.PI / 180);
                            ctx.strokeStyle = col;
                            ctx.lineWidth = w;
                            ctx.lineCap = "round";
                            ctx.beginPath();
                            ctx.moveTo(0, tail || 0);
                            ctx.lineTo(0, -len);
                            ctx.stroke();
                            ctx.restore();
                        }

                        hand(hA, hourLen, Math.max(2.5, r * 0.055), "#ffffff", r * 0.08);
                        hand(mA, minuteLen, Math.max(2.0, r * 0.040), "#ffffff", r * 0.08);
                        hand(sA, secLen, Math.max(1.2, r * 0.018), "#FF9F0A", r * 0.16);

                        ctx.fillStyle = "#FF9F0A";
                        ctx.beginPath(); ctx.arc(cx, cy, Math.max(2.5, r * 0.045), 0, Math.PI * 2); ctx.fill();
                        ctx.fillStyle = "#ffffff";
                        ctx.beginPath(); ctx.arc(cx, cy, Math.max(1.2, r * 0.020), 0, Math.PI * 2); ctx.fill();
                    }
                }
            }
        }
    }
}
