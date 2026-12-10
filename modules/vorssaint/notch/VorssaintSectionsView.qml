import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../services"

Item {
    id: root

    signal moduleSelected(string mod)
    signal backRequested()

    implicitWidth: parent.width
    implicitHeight: 280

    readonly property var allModules: [
        { id: "controls", title: "Controls", icon: "🎛", key: "⌥⌘C", tint: "#ffffff" },
        { id: "mixer", title: "Volume mixer", icon: "🔊", key: "⌥⌘V", tint: "#ffffff" },
        { id: "timer", title: "Timer", icon: "⏱", key: "⌥⌘R", tint: "#ff9f0a" },
        { id: "music", title: "Now Playing", icon: "🎵", key: "⌥⌘M", tint: "#ff2d55" },
        { id: "captures", title: "Recent captures", icon: "📷", key: "⌥⌘S", tint: "#ffffff" },
        { id: "files", title: "Files", icon: "📥", key: "⌥⌘F", tint: "#ffffff" },
        { id: "system", title: "System", icon: "⚡", key: "⌥⌘I", tint: "#ffffff" },
        { id: "tools", title: "Tools", icon: "🪄", key: "⌥⌘T", tint: "#ffffff" },
        { id: "notifications", title: "Notifications", icon: "🔔", key: "⌥⌘N", tint: "#ffffff" },
        { id: "camera", title: "Camera mirror", icon: "🎥", key: "⌥⌘W", tint: "#ffffff" },
        { id: "scratchpad", title: "Scratchpad", icon: "📝", key: "⌥⌘P", tint: "#ffffff" }
    ]

    property bool isDraggingAny: false
    property string draggingModuleId: ""

    // Left Shelf Drag Drop Zone Target Indicator
    Rectangle {
        id: dropZoneIndicator
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: 4
        width: 36
        radius: 12
        visible: root.isDraggingAny
        color: Qt.rgba(0.04, 0.52, 1.0, 0.25)
        border.color: "#0a84ff"
        border.width: 1.5
        z: 20

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 4
            Text { text: "📌"; font.pixelSize: 13; Layout.alignment: Qt.AlignHCenter }
            Text {
                text: "P\nI\nN"; font.pixelSize: 8; font.bold: true; color: "#ffffff"
                Layout.alignment: Qt.AlignHCenter
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // ── 1. Top Header Bar: Back Chevron + Search Pill (matching f0dfae38.jpg) ──
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Back Arrow Button
            Rectangle {
                width: 26
                height: 26
                radius: 13
                color: backMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "‹"
                    font.pixelSize: 18
                    font.bold: true
                    color: "#ffffff"
                }

                MouseArea {
                    id: backMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Settings.setVorssaintShowingSections(false)
                }
            }

            // "Find a section" Search Pill
            Rectangle {
                width: 170
                height: 28
                radius: 14
                color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
                border.color: Qt.rgba(1.0, 1.0, 1.0, 0.12)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 6

                    Text {
                        text: "🔍"
                        font.pixelSize: 11
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.5)
                    }

                    TextInput {
                        id: searchBox
                        Layout.fillWidth: true
                        color: "#ffffff"
                        font.pixelSize: 11
                        clip: true
                        selectByMouse: true

                        Text {
                            text: "Find a section"
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.40)
                            font.pixelSize: 11
                            visible: !searchBox.text
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }

        // ── 2. 5-Column GridView (Matching exact MacBook arrangement) ──
        GridView {
            id: gridView
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: Math.floor(width / 5)
            cellHeight: 74

            model: root.filteredModules()

            delegate: Item {
                id: dItem
                required property var modelData
                readonly property var itemData: modelData
                width: gridView.cellWidth
                height: gridView.cellHeight

                Rectangle {
                    id: tileCard
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: 12

                    readonly property bool isCurrent: Settings.vorssaintActiveModule === dItem.itemData.id
                    readonly property bool isPinned: Settings.isQuickButtonPinned(dItem.itemData.id)
                    readonly property bool hovered: tileMouse.containsMouse
                    readonly property bool pressed: tileMouse.pressed

                    color: isCurrent ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : (hovered ? Qt.rgba(1.0, 1.0, 1.0, 0.10) : Qt.rgba(1.0, 1.0, 1.0, 0.05))
                    border.color: isCurrent ? "#ffffff" : (isPinned ? "#0a84ff" : (hovered ? Qt.rgba(1.0, 1.0, 1.0, 0.25) : Qt.rgba(1.0, 1.0, 1.0, 0.08)))
                    border.width: isCurrent ? 1.5 : (isPinned ? 1.5 : 1)

                    scale: pressed ? 0.96 : (hovered ? 1.02 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    // Pin Badge Button (Top Left)
                    Rectangle {
                        id: pinBadge
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.margins: 5
                        width: 14
                        height: 14
                        radius: 7
                        visible: tileCard.hovered || tileCard.isPinned
                        color: tileCard.isPinned ? "#0a84ff" : (pinMouse.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.25) : Qt.rgba(1.0, 1.0, 1.0, 0.10))
                        z: 10

                        Text {
                            anchors.centerIn: parent
                            text: "📌"
                            font.pixelSize: 8
                            color: "#ffffff"
                        }

                        MouseArea {
                            id: pinMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Settings.toggleQuickButton(dItem.itemData.id);
                            }
                        }
                    }

                    // Active Checkmark Badge (Top Right)
                    Rectangle {
                        visible: tileCard.isCurrent
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 6
                        width: 12
                        height: 12
                        radius: 6
                        color: "#ffffff"

                        Text {
                            anchors.centerIn: parent
                            text: "✓"
                            font.pixelSize: 8
                            font.bold: true
                            color: "#000000"
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - 10
                        spacing: 2

                        // Section Icon
                        Text {
                            text: dItem.itemData.icon
                            font.pixelSize: 18
                            color: tileCard.isCurrent ? dItem.itemData.tint : "#ffffff"
                            Layout.alignment: Qt.AlignHCenter
                        }

                        // Section Title
                        Text {
                            text: dItem.itemData.title
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            Layout.alignment: Qt.AlignHCenter
                        }

                        // Keyboard Shortcut
                        Text {
                            text: dItem.itemData.key
                            font.pixelSize: 9
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.45)
                            Layout.alignment: Qt.AlignHCenter
                        }
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor

                        drag.target: tileCard
                        drag.axis: Drag.XAxis
                        drag.minimumX: -120
                        drag.maximumX: 40

                        onPressed: {
                            root.isDraggingAny = true;
                            root.draggingModuleId = dItem.itemData.id;
                        }

                        onReleased: {
                            root.isDraggingAny = false;
                            if (tileCard.x < -40) {
                                // Dragged to left shelf! Pin it!
                                if (!Settings.isQuickButtonPinned(dItem.itemData.id)) {
                                    Settings.toggleQuickButton(dItem.itemData.id);
                                }
                            }
                            tileCard.x = 0;
                        }

                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton) {
                                Settings.toggleQuickButton(dItem.itemData.id);
                            } else {
                                Settings.set("vorssaintActiveModule", dItem.itemData.id);
                                Settings.setVorssaintShowingSections(false);
                                root.moduleSelected(dItem.itemData.id);
                            }
                        }
                    }
                }
            }
        }
    }

    function filteredModules() {
        var q = searchBox.text.trim().toLowerCase();
        if (!q) return allModules;
        return allModules.filter(function(m) {
            return m.title.toLowerCase().indexOf(q) !== -1 || m.id.toLowerCase().indexOf(q) !== -1;
        });
    }
}
