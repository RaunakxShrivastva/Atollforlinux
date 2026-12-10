import QtQuick
import QtQuick.Layouts
import "../../../../services"

Item {
    id: root

    property bool isPlaying: MPRISService.playbackState === "Playing"
    property string trackTitle: MPRISService.trackTitle || "Not Playing"
    property string artistName: MPRISService.trackArtist || ""
    property string albumArt: MPRISService.albumArtUrl || ""

    implicitHeight: 28
    implicitWidth: contentRow.implicitWidth + 20

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 8

        // Left Wing: Album Art Thumbnail
        Rectangle {
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
            radius: 10
            color: "#222226"
            clip: true

            Image {
                anchors.fill: parent
                source: root.albumArt
                fillMode: Image.PreserveAspectCrop
                visible: root.albumArt !== ""
            }

            Text {
                anchors.centerIn: parent
                text: "♫"
                font.pixelSize: 11
                color: "#8e8e93"
                visible: root.albumArt === ""
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                onClicked: function(mouse) {
                    mouse.accepted = true;
                    Settings.setVorssaintShowingSections(false);
                    Settings.setVorssaintActiveModule("music");
                    Settings.setVorssaintExpanded(true);
                }
            }
        }

        // Center: Track Title
        Text {
            Layout.maximumWidth: 140
            text: root.trackTitle
            color: "#ffffff"
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        // Right Wing: Live Dancing Equalizer
        NotchLiveEqualizerBars {
            isPlaying: root.isPlaying
            tint: "#30d158"
        }
    }
}
