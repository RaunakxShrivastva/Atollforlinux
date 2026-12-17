// Ported from kelian-4/lickintosh (MIT / GPL-3.0 compatible) for Atoll / MacShell
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

Scope {
    id: root

    property bool enabled: true
    property string deviceName: ""
    property real pct: -1
    property bool isCharging: false
    property bool isAirpods: false
    property int xPos: 0
    property bool _visible: false
    property string fontFamily: "SF Pro Text"
    property var _knownConnected: ({})
    property bool _booted: false

    function showDevice(name, batteryPct, charging) {
        if (!enabled) return;
        deviceName = name || "Bluetooth Device";
        pct = (batteryPct !== undefined && batteryPct !== null) ? Number(batteryPct) : -1;
        isCharging = !!charging;
        isAirpods = /airpods|earbuds|pods|buds/i.test(deviceName);
        _panelLoader.active = true;
        _visible = true;
        _hideTimer.restart();
    }

    function toggle() {
        if (_visible) dismiss();
        else showDevice(deviceName || "AirPods Pro", pct >= 0 ? pct : 86, false);
    }

    function dismiss() {
        _visible = false;
        _unloadTimer.restart();
    }

    IpcHandler {
        target: "btBatteryPopup"
        function testShow(): void {
            root.showDevice("AirPods Pro", 86, false);
        }
    }

    // Poll connected Bluetooth audio/input devices via bluetoothctl + upower for connect popups
    Timer {
        interval: 4000
        running: root.enabled
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!btPollProc.running) btPollProc.running = true
    }

    Process {
        id: btPollProc
        command: ["sh", "-c",
            "command -v bluetoothctl >/dev/null 2>&1 || exit 0; "
            + "for mac in $(bluetoothctl devices Connected 2>/dev/null | awk '{print $2}'); do "
            + "  info=$(bluetoothctl info \"$mac\" 2>/dev/null); "
            + "  name=$(printf '%s\\n' \"$info\" | sed -n 's/^[[:space:]]*Name: //p' | head -1); "
            + "  bat=$(printf '%s\\n' \"$info\" | sed -n 's/.*Battery Percentage: .*(\\([0-9]*\\)).*/\\1/p' | head -1); "
            + "  echo \"$mac|$name|$bat\"; "
            + "done"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n");
                var nowConnected = {};
                for (var i = 0; i < lines.length; i++) {
                    var parts = lines[i].split("|");
                    if (parts.length < 2 || !parts[0]) continue;
                    var mac = parts[0].trim();
                    var name = parts[1].trim() || mac;
                    var bat = parts.length > 2 && parts[2].trim() !== "" ? parseInt(parts[2].trim(), 10) : -1;
                    nowConnected[mac] = true;
                    if (root._booted && !root._knownConnected[mac]) {
                        root.showDevice(name, bat, false);
                    }
                }
                root._knownConnected = nowConnected;
                root._booted = true;
            }
        }
    }

    Timer {
        id: _hideTimer
        interval: 4000
        repeat: false
        onTriggered: root.dismiss()
    }

    Timer {
        id: _unloadTimer
        interval: 220
        repeat: false
        onTriggered: _panelLoader.active = false
    }

    Loader {
        id: _panelLoader
        active: false
        sourceComponent: Component {
            PanelWindow {
                screen: {
                    var focused = Hyprland.focusedMonitor;
                    if (focused) {
                        var s = Quickshell.screens.find(function(sc) { return sc.name === focused.name; });
                        if (s) return s;
                    }
                    return Quickshell.screens[0];
                }

                WlrLayershell.namespace: "quickshell:btbattery"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                color: "transparent"
                exclusiveZone: -1
                mask: Region { item: pill }

                anchors {
                    top: true
                    right: true
                }

                implicitWidth: 324
                implicitHeight: 108

                Item {
                    id: pill
                    width: 300
                    height: 54
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 40
                    anchors.rightMargin: 14

                    opacity: root._visible ? 1.0 : 0.0
                    scale: root._visible ? 1.0 : 0.94

                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 0.25 } }
                    transformOrigin: Item.TopRight

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.dismiss()
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 27
                        color: Qt.rgba(0.11, 0.11, 0.13, 0.84)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.22)
                    }

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: 14
                            rightMargin: 14
                        }
                        spacing: 10

                        Image {
                            source: root.isAirpods
                                ? Qt.resolvedUrl("assets/lick/devices/airpods.png")
                                : (Quickshell.iconPath("bluetooth-active", true) || Qt.resolvedUrl("assets/lick/devices/airpods-pro.svg"))
                            width: 24
                            height: 20
                            fillMode: Image.PreserveAspectFit
                            sourceSize: Qt.size(48, 48)
                            Layout.alignment: Qt.AlignVCenter
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 1

                            Text {
                                text: root.deviceName
                                font.family: root.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                color: "#ffffff"
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                            }

                            Text {
                                text: root.isCharging ? "Charging" : "Connected"
                                font.family: root.fontFamily
                                font.pixelSize: 11
                                color: Qt.rgba(1, 1, 1, 0.58)
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }

                        Item {
                            id: ringItem
                            width: 40
                            height: 40
                            Layout.alignment: Qt.AlignVCenter
                            visible: root.pct >= 0

                            readonly property color ringColor: {
                                if (root.pct <= 10) return "#FF453A";
                                if (root.pct <= 20) return "#FF9F0A";
                                return "#30D158";
                            }

                            onRingColorChanged: ringCanvas.requestPaint()
                            Component.onCompleted: ringCanvas.requestPaint()

                            Connections {
                                target: root
                                function onPctChanged() { ringCanvas.requestPaint(); }
                            }

                            Canvas {
                                id: ringCanvas
                                anchors.fill: parent
                                onPaint: {
                                    var ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    var cx = width / 2;
                                    var cy = height / 2;
                                    var r = width / 2 - 3.5;
                                    var lw = 4;
                                    var pct = Math.max(0, Math.min(1, root.pct / 100.0));

                                    ctx.beginPath();
                                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                    ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.18);
                                    ctx.lineWidth = lw;
                                    ctx.stroke();

                                    if (pct > 0) {
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * pct);
                                        ctx.strokeStyle = ringItem.ringColor;
                                        ctx.lineWidth = lw;
                                        ctx.lineCap = "round";
                                        ctx.stroke();
                                    }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: root.pct >= 0 ? Math.round(root.pct).toString() : ""
                                font.family: root.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                color: "#ffffff"
                            }
                        }

                        Text {
                            text: "N/A"
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            color: Qt.rgba(1, 1, 1, 0.45)
                            visible: root.pct < 0
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }
                }
            }
        }
    }
}
