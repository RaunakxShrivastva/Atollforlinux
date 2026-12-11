import QtQuick
import "kde_widgets/clock_digital" as KDEDigital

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

            FontLoader { id: barlowMedium; source: Qt.resolvedUrl("kde_assets/fonts/barlow_medium.ttf") }

            property date now: new Date()
            readonly property int hour12: ((now.getHours() + 11) % 12) + 1
            readonly property int minute: now.getMinutes()
            readonly property color fg: (parent && parent.ctx) ? parent.ctx.fg : "#ffffff"

            Timer {
                interval: 1000
                repeat: true
                running: true
                onTriggered: {
                    var n = new Date();
                    if (n.getMinutes() !== body.now.getMinutes() || n.getHours() !== body.now.getHours())
                        body.now = n;
                }
            }

            KDEDigital.TickRing {
                id: ticks
                anchors.fill: parent
                cornerRadius: 28
                roundness: 1.0
                outerInset: 0.05
                tickLength: 0.026
                cornerOuterExtension: 0.012
                tickWidthPx: 2.2
                baseOpacity: 0.22
                tickColor: body.fg
            }

            Timer {
                id: secT
                interval: Math.max(16, 1000 - (Date.now() % 1000))
                repeat: true
                running: body.visible
                onTriggered: {
                    var ms = Date.now() % 60000;
                    ticks.secondHandAngle = Math.floor(ms / 1000) * 6;
                    secT.interval = Math.max(16, 1000 - (Date.now() % 1000));
                }
            }

            KDEDigital.DigitalTime {
                anchors.centerIn: parent
                fontFamily: barlowMedium.status === FontLoader.Ready ? barlowMedium.name : root.fam
                fontPixelSize: Math.min(body.width, body.height) * 0.60
                availableWidth: Math.max(40, body.width - 2 * Math.min(body.width, body.height) * 0.15)
                hour: body.hour12
                minute: body.minute
                digitOpacity: 0.72
                textColor: body.fg
            }
        }
    }
}
