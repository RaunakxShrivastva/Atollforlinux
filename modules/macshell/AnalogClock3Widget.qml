import QtQuick
import "kde_widgets/clock_analog_3" as KDEClock3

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

            FontLoader { id: sfRounded; source: Qt.resolvedUrl("kde_assets/fonts/sf_pro_rounded.otf") }

            property real hourAngle: 0
            property real minuteAngle: 0
            property real secondAngle: 0
            function sync() {
                var d = new Date();
                var s = d.getSeconds() + d.getMilliseconds() / 1000;
                var m = d.getMinutes() + s / 60;
                var h = (d.getHours() % 12) + m / 60;
                hourAngle = h * 30;
                minuteAngle = m * 6;
                secondAngle = s * 6;
            }
            Component.onCompleted: sync()
            Timer { interval: 50; repeat: true; running: body.visible; onTriggered: body.sync() }

            Item {
                anchors.fill: parent
                anchors.margins: Math.min(body.width, body.height) * 0.08

                Rectangle {
                    width: Math.min(parent.width, parent.height)
                    height: width
                    anchors.centerIn: parent
                    radius: width / 2
                    color: Qt.rgba(1, 1, 1, 0.20)
                }

                KDEClock3.HourDial {
                    anchors.fill: parent
                    cornerRadius: 28
                    roundness: 1.0
                    tickColor: "#ffffff"
                    baseOpacity: 0.22
                    hourOpacity: 0.36
                }

                // 12, 3, 6, 9 numerals
                Repeater {
                    model: [
                        { n: "12", ax: 0.50, ay: 0.14 },
                        { n: "3",  ax: 0.86, ay: 0.50 },
                        { n: "6",  ax: 0.50, ay: 0.86 },
                        { n: "9",  ax: 0.14, ay: 0.50 }
                    ]
                    delegate: Text {
                        required property var modelData
                        x: parent.width * modelData.ax - width / 2
                        y: parent.height * modelData.ay - height / 2
                        text: modelData.n
                        color: "#ffffff"
                        opacity: 0.88
                        font.family: sfRounded.status === FontLoader.Ready ? sfRounded.name : root.fam
                        font.pixelSize: Math.max(11, Math.min(body.width, body.height) * 0.11)
                        font.weight: Font.DemiBold
                    }
                }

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
                        hand(hA, r * 0.50, Math.max(2.5, r * 0.055), "#ffffff", r * 0.08);
                        hand(mA, r * 0.78, Math.max(2.0, r * 0.040), "#ffffff", r * 0.08);
                        hand(sA, r * 0.88, Math.max(1.2, r * 0.018), "#FF9F0A", r * 0.16);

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
