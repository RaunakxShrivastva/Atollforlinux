import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../theme"

Item {
    id: root

    readonly property bool wantsKeyboard: padArea.activeFocus
    readonly property string dataDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/atoll"
    property string noteText: ""
    property bool ready: false
    property bool copied: false

    Process { command: ["mkdir", "-p", root.dataDir]; running: true }

    FileView {
        id: padFile
        path: root.dataDir + "/scratchpad.txt"
        printErrors: false
        onLoaded: {
            root.noteText = text();
            root.ready = true;
        }
        onLoadFailed: root.ready = true
    }

    Timer {
        id: saveDebounce
        interval: 350
        onTriggered: if (root.ready) padFile.setText(root.noteText)
    }

    Timer {
        id: copiedTimer
        interval: 1200
        onTriggered: root.copied = false
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Quick Scratchpad (auto-saved)"
                color: Qt.rgba(1, 1, 1, 0.55)
                font.family: Typography.family
                font.pixelSize: 11
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                width: 52; height: 22; radius: 7
                color: root.copied ? Qt.rgba(0.19, 0.82, 0.35, 0.25) : Qt.rgba(1, 1, 1, 0.08)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.14)
                Text {
                    anchors.centerIn: parent
                    text: root.copied ? "Copied" : "Copy"
                    color: root.copied ? "#30D158" : Colors.white
                    font.family: Typography.family
                    font.pixelSize: 10
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Quickshell.execDetached(["wl-copy", root.noteText]);
                        root.copied = true;
                        copiedTimer.restart();
                    }
                }
            }
            Rectangle {
                width: 48; height: 22; radius: 7
                color: Qt.rgba(1, 1, 1, 0.08)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.14)
                Text {
                    anchors.centerIn: parent
                    text: "Clear"
                    color: Qt.rgba(1, 0.45, 0.4, 0.95)
                    font.family: Typography.family
                    font.pixelSize: 10
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.noteText = "";
                        padFile.setText("");
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: Qt.rgba(1, 1, 1, 0.07)
            border.width: 1
            border.color: padArea.activeFocus ? Qt.rgba(0.04, 0.52, 1, 0.6) : Qt.rgba(1, 1, 1, 0.12)

            TextArea {
                id: padArea
                anchors.fill: parent
                anchors.margins: 6
                text: root.noteText
                placeholderText: "Jot down quick thoughts, commands, or links…"
                placeholderTextColor: Qt.rgba(1, 1, 1, 0.35)
                color: Colors.white
                font.family: Typography.family
                font.pixelSize: 12
                wrapMode: TextEdit.Wrap
                background: Item {}
                onTextChanged: {
                    if (root.ready && text !== root.noteText) {
                        root.noteText = text;
                        saveDebounce.restart();
                    }
                }
            }
        }
    }
}
