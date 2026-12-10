import QtQuick
import QtQuick.Layouts
import "../../../../services"

Item {
    id: root

    property bool isPlaying: MPRISService.playbackState === "Playing"
    property bool hasNotice: false
    property string activeNotice: ""
    property real noticeLevel: 0.5
    property bool mascotEnabled: Settings.vorssaintMascotEnabled

    implicitHeight: 32
    implicitWidth: mainRow.implicitWidth + 24

    RowLayout {
        id: mainRow
        anchors.centerIn: parent
        spacing: 10

        // Companion Mascot (on left edge when enabled)
        VorssaintMascotView {
            id: mascot
            visible: root.mascotEnabled
            Layout.alignment: Qt.AlignVCenter
        }

        // Active Capsule Content
        Loader {
            id: contentLoader
            Layout.alignment: Qt.AlignVCenter

            sourceComponent: {
                if (root.hasNotice) return noticeComp;
                if (root.isPlaying) return musicComp;
                return restingComp;
            }
        }
    }

    Component {
        id: noticeComp
        VorssaintNoticeView {
            level: root.noticeLevel
        }
    }

    Component {
        id: musicComp
        VorssaintMusicStrip {}
    }

    Component {
        id: restingComp
        Item {
            implicitWidth: root.mascotEnabled ? 8 : 120
            implicitHeight: 20
            Text {
                anchors.centerIn: parent
                text: root.mascotEnabled ? "" : "Dynamic Island"
                color: Qt.rgba(1.000, 1.000, 1.000, 0.400)
                font.pixelSize: 11
                font.weight: Font.Medium
                visible: !root.mascotEnabled
            }
        }
    }
}
