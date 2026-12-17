// Ported from kelian-4/lickintosh (MIT / GPL-3.0 compatible) for Atoll / MacShell
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: win

    property string path: ""
    property var sel: []
    property string fontFamily: "SF Pro Text"
    readonly property int selectedCount: win.sel.filter(function(v) { return v; }).length

    signal applied(var hours)
    signal canceled()

    function toggle(i) {
        var a = win.sel.slice();
        a[i] = !a[i];
        win.sel = a;
    }

    function apply() {
        if (win.selectedCount === 0) return;
        var out = [];
        for (var i = 0; i < 24; i++) if (win.sel[i]) out.push(i);
        win.applied(out);
    }

    Component.onCompleted: {
        var a = [];
        for (var i = 0; i < 24; i++) a.push(false);
        a[new Date().getHours()] = true;
        win.sel = a;
        card.forceActiveFocus();
    }

    screen: {
        var focused = Hyprland.focusedMonitor;
        if (focused) {
            var s = Quickshell.screens.find(function(sc) { return sc.name === focused.name; });
            if (s) return s;
        }
        return Quickshell.screens[0];
    }

    anchors { top: true; left: true; right: true; bottom: true }
    color: "transparent"
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:wallpaper-hours"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    MouseArea {
        anchors.fill: parent
        onClicked: win.canceled()
    }

    Item {
        id: card
        width: 440
        height: _col.implicitHeight + 40
        anchors.centerIn: parent
        focus: true

        Keys.onEscapePressed: win.canceled()
        Keys.onReturnPressed: win.apply()
        Keys.onEnterPressed: win.apply()

        MouseArea {
            anchors.fill: parent
            onClicked: e => { e.accepted = true; }
        }

        Rectangle {
            anchors.fill: parent
            radius: 18
            color: Qt.rgba(0.10, 0.10, 0.12, 0.88)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.22)
        }

        ColumnLayout {
            id: _col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 20
            spacing: 14

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 192
                Layout.preferredHeight: 112
                radius: 10
                clip: true
                color: "#25000000"

                Image {
                    anchors.fill: parent
                    source: win.path !== "" ? "file://" + win.path : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(384, 224)
                }
            }

            Text {
                Layout.fillWidth: true
                text: "Which hours should use this wallpaper?"
                color: "#FFFFFF"
                font.family: win.fontFamily
                font.pixelSize: 15
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }

            GridLayout {
                Layout.alignment: Qt.AlignHCenter
                columns: 6
                columnSpacing: 6
                rowSpacing: 6

                Repeater {
                    model: 24
                    delegate: Rectangle {
                        required property int index
                        readonly property bool on: !!win.sel[index]
                        width: 56
                        height: 30
                        radius: 8
                        color: on ? "#0A84FF" : Qt.rgba(1, 1, 1, 0.10)
                        border.width: 1
                        border.color: on ? "#40A9FF" : Qt.rgba(1, 1, 1, 0.14)

                        Text {
                            anchors.centerIn: parent
                            text: (index < 10 ? "0" : "") + index + ":00"
                            color: "#FFFFFF"
                            font.family: win.fontFamily
                            font.pixelSize: 11
                            font.weight: on ? Font.Bold : Font.Normal
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.toggle(index)
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    height: 34
                    radius: 9
                    color: Qt.rgba(1, 1, 1, 0.12)
                    Text {
                        anchors.centerIn: parent
                        text: "Cancel"
                        color: "#FFFFFF"
                        font.family: win.fontFamily
                        font.pixelSize: 13
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.canceled()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 34
                    radius: 9
                    opacity: win.selectedCount > 0 ? 1 : 0.45
                    color: "#0A84FF"
                    Text {
                        anchors.centerIn: parent
                        text: "Apply (" + win.selectedCount + "h)"
                        color: "#FFFFFF"
                        font.family: win.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.apply()
                    }
                }
            }
        }
    }
}
