import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../theme"

Item {
    id: root

    readonly property bool wantsKeyboard: snipTitle.activeFocus || snipBody.activeFocus
    readonly property string dataDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/atoll"

    property var snippets: [
        { id: "s1", title: "Email", text: "hello@example.com", secret: false },
        { id: "s2", title: "API Key", text: "sk-live-secret-token", secret: true }
    ]
    property bool ready: false
    property bool newSecret: false
    property string copiedId: ""

    Process { command: ["mkdir", "-p", root.dataDir]; running: true }

    FileView {
        id: snipFile
        path: root.dataDir + "/snippets.json"
        printErrors: false
        onLoaded: {
            try {
                var arr = JSON.parse(text());
                if (Array.isArray(arr)) root.snippets = arr;
            } catch (e) {}
            root.ready = true;
        }
        onLoadFailed: root.ready = true
    }

    function save() {
        snipFile.setText(JSON.stringify(snippets, null, 2));
    }

    function addSnippet(title, body, secret) {
        if (!body || body.trim() === "") return;
        var next = snippets.slice();
        next.unshift({ id: "s" + Date.now(), title: (title && title.trim() !== "") ? title.trim() : "Snippet", text: body, secret: !!secret });
        snippets = next;
        save();
    }

    function removeSnippet(id) {
        snippets = snippets.filter(function(x) { return x.id !== id; });
        save();
    }

    function copySnippet(item) {
        Quickshell.execDetached(["wl-copy", String(item.text || "")]);
        copiedId = item.id;
        copiedReset.restart();
    }

    Timer { id: copiedReset; interval: 1200; onTriggered: root.copiedId = "" }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            TextField {
                id: snipTitle
                Layout.preferredWidth: 110
                implicitHeight: 28
                placeholderText: "Label"
                placeholderTextColor: Qt.rgba(1, 1, 1, 0.35)
                color: Colors.white
                font.family: Typography.family
                font.pixelSize: 11
                background: Rectangle {
                    radius: 8
                    color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1
                    border.color: snipTitle.activeFocus ? Qt.rgba(0.04, 0.52, 1, 0.7) : Qt.rgba(1, 1, 1, 0.14)
                }
            }

            TextField {
                id: snipBody
                Layout.fillWidth: true
                implicitHeight: 28
                placeholderText: "Snippet text…"
                placeholderTextColor: Qt.rgba(1, 1, 1, 0.35)
                color: Colors.white
                font.family: Typography.family
                font.pixelSize: 11
                echoMode: root.newSecret ? TextInput.Password : TextInput.Normal
                background: Rectangle {
                    radius: 8
                    color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1
                    border.color: snipBody.activeFocus ? Qt.rgba(0.04, 0.52, 1, 0.7) : Qt.rgba(1, 1, 1, 0.14)
                }
                onAccepted: {
                    root.addSnippet(snipTitle.text, snipBody.text, root.newSecret);
                    snipTitle.text = ""; snipBody.text = "";
                }
            }

            Rectangle {
                width: 28; height: 28; radius: 8
                color: root.newSecret ? Qt.rgba(1, 0.62, 0.04, 0.25) : Qt.rgba(1, 1, 1, 0.08)
                border.width: 1
                border.color: root.newSecret ? Qt.rgba(1, 0.62, 0.04, 0.6) : Qt.rgba(1, 1, 1, 0.14)
                Text {
                    anchors.centerIn: parent
                    text: root.newSecret ? "🔒" : "🔓"
                    font.pixelSize: 11
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.newSecret = !root.newSecret
                }
            }

            Rectangle {
                width: 48; height: 28; radius: 8
                color: "#0A84FF"
                Text {
                    anchors.centerIn: parent
                    text: "Add"
                    color: Colors.white
                    font.family: Typography.family
                    font.pixelSize: 11
                    font.weight: Typography.semibold
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.addSnippet(snipTitle.text, snipBody.text, root.newSecret);
                        snipTitle.text = ""; snipBody.text = "";
                    }
                }
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 5
            model: root.snippets

            delegate: Rectangle {
                required property var modelData
                property bool revealed: false
                width: ListView.view.width
                height: 32
                radius: 8
                color: root.copiedId === modelData.id ? Qt.rgba(0.19, 0.82, 0.35, 0.22)
                     : (snMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07))
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.10)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 8

                    Text {
                        text: modelData.title
                        color: Colors.white
                        font.family: Typography.family
                        font.pixelSize: 11
                        font.weight: Typography.semibold
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.copiedId === modelData.id ? "Copied!"
                            : ((modelData.secret && !revealed) ? "••••••••••••" : modelData.text)
                        color: root.copiedId === modelData.id ? "#30D158" : Qt.rgba(1, 1, 1, 0.65)
                        font.family: Typography.family
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: !!modelData.secret
                        text: revealed ? "🙈" : "👁"
                        font.pixelSize: 11
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: revealed = !revealed
                        }
                    }
                    Text {
                        text: "✕"
                        color: Qt.rgba(1, 1, 1, 0.45)
                        font.pixelSize: 11
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.removeSnippet(modelData.id)
                        }
                    }
                }

                MouseArea {
                    id: snMa
                    anchors.fill: parent
                    anchors.rightMargin: 44
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.copySnippet(modelData)
                }
            }
        }
    }
}
