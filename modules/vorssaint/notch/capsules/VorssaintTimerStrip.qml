import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property string remainingText: "24:50"
    property real progress: 0.82 // 0.0 - 1.0

    implicitHeight: 28
    implicitWidth: timerRow.implicitWidth + 20

    RowLayout {
        id: timerRow
        anchors.centerIn: parent
        spacing: 8

        // Orange timer ring
        Canvas {
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                ctx.strokeStyle = Qt.rgba(1.000, 0.624, 0.039, 0.250);
                ctx.lineWidth = 2.2;
                ctx.beginPath();
                ctx.arc(9, 9, 7.5, 0, 2 * Math.PI);
                ctx.stroke();

                ctx.strokeStyle = "#ff9f0a";
                ctx.lineWidth = 2.2;
                ctx.beginPath();
                ctx.arc(9, 9, 7.5, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * root.progress);
                ctx.stroke();
            }
        }

        Text {
            text: root.remainingText
            color: "#ff9f0a"
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }
}
