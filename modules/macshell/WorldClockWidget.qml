import QtQuick
import "kde_widgets/clock_digital" as KDEDigital

CardWidget {
    id: root
    property string cityCode: "TYO"
    property int offsetMinutes: 540   // Tokyo UTC+9

    content: Component {
        Item {
            id: body
            anchors.fill: parent
            anchors.leftMargin: -16
            anchors.rightMargin: -16
            anchors.topMargin: -14
            anchors.bottomMargin: -14

            FontLoader { id: barlowMedium; source: Qt.resolvedUrl("kde_assets/fonts/barlow_medium.ttf") }
            FontLoader { id: sfRounded; source: Qt.resolvedUrl("kde_assets/fonts/sf_pro_rounded.otf") }

            property date now: new Date()
            readonly property color fg: (parent && parent.ctx) ? parent.ctx.fg : "#ffffff"

            readonly property date cityDate: {
                var utcMs = now.getTime() + now.getTimezoneOffset() * 60000;
                return new Date(utcMs + root.offsetMinutes * 60000);
            }
            readonly property int hour12: ((cityDate.getHours() + 11) % 12) + 1
            readonly property int minute: cityDate.getMinutes()
            readonly property string diffText: {
                var localOff = -now.getTimezoneOffset();
                var diffHrs = (root.offsetMinutes - localOff) / 60;
                if (diffHrs === 0) return "LOCAL";
                var sign = diffHrs > 0 ? "+" : "";
                return sign + diffHrs + (Math.abs(diffHrs) === 1 ? "HR" : "HRS");
            }

            Timer {
                interval: 5000
                repeat: true
                running: true
                onTriggered: body.now = new Date()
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
                interval: 1000
                repeat: true
                running: body.visible
                onTriggered: {
                    var ms = Date.now() % 60000;
                    ticks.secondHandAngle = Math.floor(ms / 1000) * 6;
                }
            }

            KDEDigital.DigitalTime {
                anchors.centerIn: parent
                fontFamily: barlowMedium.status === FontLoader.Ready ? barlowMedium.name : root.fam
                fontPixelSize: Math.min(body.width, body.height) * 0.56
                availableWidth: Math.max(40, body.width - 2 * Math.min(body.width, body.height) * 0.15)
                hour: body.hour12
                minute: body.minute
                digitOpacity: 0.72
                textColor: body.fg
            }

            readonly property real _annoFont: Math.max(9, Math.min(body.width, body.height) * 0.088)
            readonly property real _annoMargin: Math.min(body.width, body.height) * 0.12

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: body._annoMargin
                text: root.cityCode
                color: body.fg
                opacity: 0.55
                font.family: sfRounded.status === FontLoader.Ready ? sfRounded.name : root.fam
                font.pixelSize: body._annoFont
                font.weight: Font.DemiBold
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: body._annoMargin
                text: body.diffText
                color: body.fg
                opacity: 0.55
                font.family: sfRounded.status === FontLoader.Ready ? sfRounded.name : root.fam
                font.pixelSize: body._annoFont
                font.weight: Font.DemiBold
            }
        }
    }
}
