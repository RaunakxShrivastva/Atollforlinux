import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../theme"

Item {
    id: root

    readonly property bool wantsKeyboard: prompterEdit.activeFocus
    readonly property string dataDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/atoll"

    property bool playing: false
    property bool editing: false
    property real scrollOffset: 0
    property real speed: 36.0
    property real fontSize: 18.0
    property string scriptText: "Welcome to Atoll Teleprompter.\n\nClick Edit to paste your script, then press Play to scroll smoothly right below your camera."
    property bool ready: false

    Process { command: ["mkdir", "-p", root.dataDir]; running: true }

    FileView {
        id: prompterFile
        path: root.dataDir + "/teleprompter.json"
        printErrors: false
        onLoaded: {
            try {
                var o = JSON.parse(text());
                if (typeof o.scriptText === "string") root.scriptText = o.scriptText;
                if (typeof o.speed === "number") root.speed = o.speed;
                if (typeof o.fontSize === "number") root.fontSize = o.fontSize;
            } catch (e) {}
            root.ready = true;
        }
        onLoadFailed: root.ready = true
    }

    function save() {
        if (!ready) return;
        prompterFile.setText(JSON.stringify({
            scriptText: scriptText,
            speed: speed,
            fontSize: fontSize
        }, null, 2));
    }

    Timer {
        interval: 33
        running: root.visible && root.playing && !root.editing
        repeat: true
        onTriggered: root.scrollOffset += root.speed * 0.033
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: Qt.rgba(1, 1, 1, 0.07)
            border.width: 1
            border.color: prompterEdit.activeFocus ? Qt.rgba(0.04, 0.52, 1, 0.6) : Qt.rgba(1, 1, 1, 0.12)
            clip: true

            Text {
                visible: !root.editing
                width: parent.width - 24
                x: 12
                y: 28 - root.scrollOffset
                text: root.scriptText
                color: Colors.white
                font.family: Typography.family
                font.pixelSize: root.fontSize
                font.weight: Typography.medium
                wrapMode: Text.WordWrap
                lineHeight: 1.32
            }

            TextArea {
                id: prompterEdit
                visible: root.editing
                anchors.fill: parent
                anchors.margins: 6
                text: root.scriptText
                color: Colors.white
                font.family: Typography.family
                font.pixelSize: 12
                wrapMode: TextEdit.Wrap
                background: Item {}
                onTextChanged: {
                    if (root.ready && text !== root.scriptText) {
                        root.scriptText = text;
                        root.save();
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                width: 60; height: 26; radius: 13
                color: root.playing ? "#FF453A" : "#30D158"
                Text {
                    anchors.centerIn: parent
                    text: root.playing ? "Pause" : "Play"
                    color: Colors.white
                    font.family: Typography.family
                    font.pixelSize: 11
                    font.weight: Typography.semibold
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.editing = false;
                        root.playing = !root.playing;
                    }
                }
            }

            Rectangle {
                width: 58; height: 26; radius: 13
                color: Qt.rgba(1, 1, 1, 0.10)
                Text {
                    anchors.centerIn: parent
                    text: "Rewind"
                    color: Colors.white
                    font.family: Typography.family
                    font.pixelSize: 11
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.playing = false;
                        root.scrollOffset = 0;
                    }
                }
            }

            Rectangle {
                width: 50; height: 26; radius: 13
                color: root.editing ? "#0A84FF" : Qt.rgba(1, 1, 1, 0.10)
                Text {
                    anchors.centerIn: parent
                    text: root.editing ? "Done" : "Edit"
                    color: Colors.white
                    font.family: Typography.family
                    font.pixelSize: 11
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.playing = false;
                        root.editing = !root.editing;
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "Size " + Math.round(root.fontSize)
                color: Qt.rgba(1, 1, 1, 0.55)
                font.family: Typography.family
                font.pixelSize: 10
            }
            Rectangle {
                width: 22; height: 22; radius: 11
                color: Qt.rgba(1, 1, 1, 0.10)
                Text { anchors.centerIn: parent; text: "−"; color: Colors.white }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.fontSize = Math.max(12, root.fontSize - 2); root.save(); }
                }
            }
            Rectangle {
                width: 22; height: 22; radius: 11
                color: Qt.rgba(1, 1, 1, 0.10)
                Text { anchors.centerIn: parent; text: "+"; color: Colors.white }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.fontSize = Math.min(34, root.fontSize + 2); root.save(); }
                }
            }

            Text {
                text: "Speed " + Math.round(root.speed)
                color: Qt.rgba(1, 1, 1, 0.55)
                font.family: Typography.family
                font.pixelSize: 10
                Layout.leftMargin: 6
            }
            Rectangle {
                width: 22; height: 22; radius: 11
                color: Qt.rgba(1, 1, 1, 0.10)
                Text { anchors.centerIn: parent; text: "−"; color: Colors.white }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.speed = Math.max(12, root.speed - 6); root.save(); }
                }
            }
            Rectangle {
                width: 22; height: 22; radius: 11
                color: Qt.rgba(1, 1, 1, 0.10)
                Text { anchors.centerIn: parent; text: "+"; color: Colors.white }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.speed = Math.min(120, root.speed + 6); root.save(); }
                }
            }
        }
    }
}
