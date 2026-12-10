import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"
import "../services"

// Control Center - macOS Tahoe / iOS 18 Design
// Perfectly proportioned for Atoll's standard notch (640x238).
Item {
    id: root

    property var audioService: null
    property var brightnessService: null
    property var caffeinateService: null
    property var mprisService: null
    property var notifService: null
    property var sysService: null

    signal galleryClicked()

    readonly property color accentColor: "#1579db"
    readonly property color cardBg: "#161618"
    readonly property color cardBorder: "#2a2a2c"
    readonly property color buttonBg: "#2d2d2d"
    readonly property color buttonHoverBg: "#3a3a3c"
    readonly property color textPrimary: "#ffffff"
    readonly property color textMuted: "#8e8e93"
    readonly property color sliderFillColor: "#dadada"

    // Dynamic state
    property string wifiSsid: "wayne"
    property bool wifiEnabled: true

    property string btDevice: "Off"
    property bool btEnabled: false

    property bool dndEnabled: false
    property bool gameModeEnabled: false
    property bool darkModeEnabled: true
    property bool nightLightEnabled: false

    property int micVolume: 100
    property bool micMuted: false

    // Active picker overlay inside Column 1: "" | "wifi" | "bluetooth"
    property string activePicker: ""

    property var wifiNetworks: []
    property var btDevices: []

    Timer {
        id: pollTimer
        interval: 3000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshState()
    }

    function refreshState() {
        wifiProc.running = true;
        btProc.running = true;
        micProc.running = true;
        nightLightProc.running = true;
        if (root.activePicker === "wifi") rescanWifi();
        if (root.activePicker === "bluetooth") rescanBt();
    }

    // Backend processes
    Process {
        id: wifiProc
        command: ["bash", "-c", "nmcli -t -f active,ssid dev wifi 2>/dev/null | grep '^yes' | cut -d: -f2"]
        stdout: SplitParser {
            onRead: data => {
                var s = data.trim();
                root.wifiSsid = s.length > 0 ? s : "Disconnected";
                root.wifiEnabled = s.length > 0;
            }
        }
    }

    Process {
        id: btProc
        command: ["bash", "-c", "powered=$(bluetoothctl show 2>/dev/null | grep 'Powered: yes'); dev=$(bluetoothctl devices Connected 2>/dev/null | head -n1 | cut -d' ' -f3-); echo \"$powered|$dev\""]
        stdout: SplitParser {
            onRead: data => {
                var parts = data.trim().split("|");
                var pow = parts[0] && parts[0].indexOf("Powered: yes") !== -1;
                root.btEnabled = pow;
                var dev = parts.length > 1 ? parts[1].trim() : "";
                root.btDevice = dev.length > 0 ? dev : "Off";
            }
        }
    }

    Process {
        id: wifiScanProc
        command: ["bash", "-c", "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list --rescan yes 2>/dev/null | head -n 12"]
        stdout: SplitParser {
            onRead: data => {
                var lines = data.trim().split("\n");
                var list = [];
                for (var i = 0; i < lines.length; i++) {
                    var p = lines[i].split(":");
                    if (p.length >= 2 && p[1].trim().length > 0) {
                        list.push({
                            inUse: (p[0].trim() === "*"),
                            ssid: p[1].trim(),
                            signal: p.length > 2 ? parseInt(p[2]) || 0 : 0,
                            security: p.length > 3 ? p[3].trim() : ""
                        });
                    }
                }
                root.wifiNetworks = list;
            }
        }
    }

    Process {
        id: btScanProc
        command: ["bash", "-c", "bluetoothctl devices 2>/dev/null | head -n 12"]
        stdout: SplitParser {
            onRead: data => {
                var lines = data.trim().split("\n");
                var list = [];
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i].trim();
                    if (line.startsWith("Device ")) {
                        var parts = line.split(" ");
                        var mac = parts[1];
                        var name = parts.slice(2).join(" ");
                        list.push({ mac: mac, name: name });
                    }
                }
                root.btDevices = list;
            }
        }
    }

    Process {
        id: micProc
        command: ["bash", "-c", "pactl get-source-volume @DEFAULT_SOURCE@ 2>/dev/null | head -n1 | awk '{print $5}' | tr -d '%'; pactl get-source-mute @DEFAULT_SOURCE@ 2>/dev/null | awk '{print $2}'"]
        stdout: SplitParser {
            onRead: data => {
                var lines = data.trim().split("\n");
                if (lines.length >= 1 && lines[0].length > 0) {
                    var v = parseInt(lines[0]);
                    if (!isNaN(v)) root.micVolume = v;
                }
                if (lines.length >= 2) {
                    root.micMuted = (lines[1].trim() === "yes");
                }
            }
        }
    }

    Process {
        id: nightLightProc
        command: ["bash", "-c", "pgrep -x hyprsunset >/dev/null && echo on || echo off"]
        stdout: SplitParser {
            onRead: data => {
                root.nightLightEnabled = (data.trim() === "on");
            }
        }
    }

    function toggleWifi() {
        var cmd = root.wifiEnabled ? "nmcli radio wifi off" : "nmcli radio wifi on";
        Quickshell.execDetached(["bash", "-c", cmd]);
        root.wifiEnabled = !root.wifiEnabled;
        if (!root.wifiEnabled) root.wifiSsid = "Disconnected";
        else pollTimer.restart();
    }

    function rescanWifi() { wifiScanProc.running = true; }

    function connectWifi(ssid) {
        Quickshell.execDetached(["bash", "-c", "nmcli dev wifi connect \"" + ssid + "\""]);
        root.activePicker = "";
        pollTimer.restart();
    }

    function toggleBt() {
        var cmd = root.btEnabled ? "bluetoothctl power off" : "bluetoothctl power on";
        Quickshell.execDetached(["bash", "-c", cmd]);
        root.btEnabled = !root.btEnabled;
        if (!root.btEnabled) root.btDevice = "Off";
        else pollTimer.restart();
    }

    function rescanBt() { btScanProc.running = true; }

    function connectBt(mac) {
        Quickshell.execDetached(["bash", "-c", "bluetoothctl connect " + mac]);
        root.activePicker = "";
        pollTimer.restart();
    }

    function disconnectBt(mac) {
        Quickshell.execDetached(["bash", "-c", "bluetoothctl disconnect " + mac]);
        root.activePicker = "";
        pollTimer.restart();
    }

    function toggleNightLight() {
        if (root.nightLightEnabled) {
            Quickshell.execDetached(["pkill", "-x", "hyprsunset"]);
            root.nightLightEnabled = false;
        } else {
            Quickshell.execDetached(["hyprsunset", "-t", "4500"]);
            root.nightLightEnabled = true;
        }
    }

    function toggleGameMode() {
        root.gameModeEnabled = !root.gameModeEnabled;
        var cmd = root.gameModeEnabled
            ? "hyprctl --batch 'keyword animations:enabled 0; keyword decoration:drop_shadow 0; keyword decoration:blur:enabled 0'"
            : "hyprctl --batch 'keyword animations:enabled 1; keyword decoration:drop_shadow 1; keyword decoration:blur:enabled 1'";
        Quickshell.execDetached(["bash", "-c", cmd]);
    }

    function toggleDarkMode() {
        root.darkModeEnabled = !root.darkModeEnabled;
        var scheme = root.darkModeEnabled ? "prefer-dark" : "prefer-light";
        Quickshell.execDetached(["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", scheme]);
    }

    function toggleDnd() {
        root.dndEnabled = !root.dndEnabled;
        Quickshell.execDetached(["bash", "-c", "makoctl mode -t dnd 2>/dev/null || dunstctl set-paused toggle 2>/dev/null || swaync-client -d -s 2>/dev/null"]);
    }

    function takeScreenCapture() {
        Quickshell.execDetached(["bash", "-c", "sleep 0.3 && grim -g \"$(slurp)\" \"$HOME/Pictures/screenshot_$(date +%s).png\""]);
    }

    function setMicVolume(val) {
        var v = Math.max(0, Math.min(100, Math.round(val)));
        root.micVolume = v;
        Quickshell.execDetached(["pactl", "set-source-volume", "@DEFAULT_SOURCE@", v + "%"]);
    }

    function toggleMicMute() {
        root.micMuted = !root.micMuted;
        Quickshell.execDetached(["pactl", "set-source-mute", "@DEFAULT_SOURCE@", "toggle"]);
    }

    function toggleCaffeinate() {
        if (root.caffeinateService && root.caffeinateService.toggle) {
            root.caffeinateService.toggle();
        } else {
            Quickshell.execDetached(["bash", "-c", "pgrep -x systemd-inhibit >/dev/null && pkill -f 'systemd-inhibit --what=idle' || systemd-inhibit --what=idle sleep infinity &"]);
        }
    }

    function formatTime(sec) {
        if (isNaN(sec) || sec <= 0) return "0:00";
        var m = Math.floor(sec / 60);
        var s = Math.floor(sec % 60);
        return m + ":" + (s < 10 ? "0" : "") + s;
    }

    implicitWidth: 578
    implicitHeight: 238

    // 3-Column Compact Balanced Layout
    RowLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 6
        anchors.bottomMargin: 6
        spacing: 10

        // ==============================================================
        // COLUMN 1: Quick Toggles Platter (168px Width, Balanced Layout)
        // ==============================================================
        Rectangle {
            Layout.preferredWidth: 168
            Layout.minimumWidth: 168
            Layout.maximumWidth: 168
            Layout.fillHeight: true
            radius: 18
            color: root.cardBg
            border.width: 1
            border.color: root.cardBorder

            // State A: 2x4 Quick Toggles Platter (Balanced 2-Column RowLayout)
            RowLayout {
                visible: root.activePicker === ""
                anchors.fill: parent
                anchors.topMargin: 10
                anchors.bottomMargin: 8
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 0

                // ---- Left Column: Wi-Fi, Focus, Dark, Awake ----
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 4

                    // 1. Wi-Fi
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            id: wifiBtn
                            width: 34; height: 34; radius: 17
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            color: root.wifiEnabled ? root.accentColor : root.buttonBg
                            SvgIcon {
                                anchors.centerIn: parent
                                iconName: "wifi"
                                size: 16
                                color: "#ffffff"
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        root.activePicker = "wifi";
                                        root.rescanWifi();
                                    } else {
                                        root.toggleWifi();
                                    }
                                }
                            }
                        }
                        Text {
                            anchors.top: wifiBtn.bottom
                            anchors.topMargin: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 4
                            text: root.wifiSsid
                            font.family: Typography.family
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            color: root.wifiEnabled ? root.textPrimary : root.textMuted
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }
                    }

                    // 3. Focus / DND
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            id: dndBtn
                            width: 34; height: 34; radius: 17
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            color: root.dndEnabled ? root.accentColor : root.buttonBg
                            SvgIcon {
                                anchors.centerIn: parent
                                iconName: "moon.fill"
                                size: 16
                                color: "#ffffff"
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleDnd()
                            }
                        }
                        Text {
                            anchors.top: dndBtn.bottom
                            anchors.topMargin: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 4
                            text: "Focus"
                            font.family: Typography.family
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            color: root.dndEnabled ? root.textPrimary : root.textMuted
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }
                    }

                    // 5. Dark Mode
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            id: darkBtn
                            width: 34; height: 34; radius: 17
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            color: root.darkModeEnabled ? root.accentColor : root.buttonBg
                            SvgIcon {
                                anchors.centerIn: parent
                                iconName: "circle.lefthalf.filled"
                                size: 16
                                color: "#ffffff"
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleDarkMode()
                            }
                        }
                        Text {
                            anchors.top: darkBtn.bottom
                            anchors.topMargin: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 4
                            text: "Dark"
                            font.family: Typography.family
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            color: root.darkModeEnabled ? root.textPrimary : root.textMuted
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }
                    }

                    // 7. Awake (Caffeinate)
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        readonly property bool isAwake: (root.caffeinateService && root.caffeinateService.isActive) || false

                        Rectangle {
                            id: awakeBtn
                            width: 34; height: 34; radius: 17
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            color: parent.isAwake ? root.accentColor : root.buttonBg
                            SvgIcon {
                                anchors.centerIn: parent
                                iconName: "cup.and.saucer"
                                size: 16
                                color: "#ffffff"
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleCaffeinate()
                            }
                        }
                        Text {
                            anchors.top: awakeBtn.bottom
                            anchors.topMargin: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 4
                            text: "Awake"
                            font.family: Typography.family
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            color: parent.isAwake ? root.textPrimary : root.textMuted
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }
                    }
                }

                // ---- Right Column: Bluetooth, Game, Night Shift, Capture ----
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 4

                    // 2. Bluetooth
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            id: btBtn
                            width: 34; height: 34; radius: 17
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            color: (root.btEnabled && root.btDevice !== "Off" && root.btDevice !== "Not connected") ? root.accentColor : root.buttonBg
                            SvgIcon {
                                anchors.centerIn: parent
                                iconName: "bluetooth"
                                size: 16
                                color: "#ffffff"
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        root.activePicker = "bluetooth";
                                        root.rescanBt();
                                    } else {
                                        root.toggleBt();
                                    }
                                }
                            }
                        }
                        Text {
                            anchors.top: btBtn.bottom
                            anchors.topMargin: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 4
                            text: (root.btEnabled && root.btDevice !== "Not connected") ? root.btDevice : "Off"
                            font.family: Typography.family
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            color: (root.btEnabled && root.btDevice !== "Off" && root.btDevice !== "Not connected") ? root.textPrimary : root.textMuted
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }
                    }

                    // 4. Game Mode
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            id: gameBtn
                            width: 34; height: 34; radius: 17
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            color: root.gameModeEnabled ? root.accentColor : root.buttonBg
                            SvgIcon {
                                anchors.centerIn: parent
                                iconName: "gamecontroller"
                                size: 16
                                color: "#ffffff"
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleGameMode()
                            }
                        }
                        Text {
                            anchors.top: gameBtn.bottom
                            anchors.topMargin: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 4
                            text: "Game"
                            font.family: Typography.family
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            color: root.gameModeEnabled ? root.textPrimary : root.textMuted
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }
                    }

                    // 6. Night Shift
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            id: nightBtn
                            width: 34; height: 34; radius: 17
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            color: root.nightLightEnabled ? root.accentColor : root.buttonBg
                            SvgIcon {
                                anchors.centerIn: parent
                                iconName: "sun.max"
                                size: 16
                                color: "#ffffff"
                                fill: false
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleNightLight()
                            }
                        }
                        Text {
                            anchors.top: nightBtn.bottom
                            anchors.topMargin: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 4
                            text: "Night Shift"
                            font.family: Typography.family
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            color: root.nightLightEnabled ? root.textPrimary : root.textMuted
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }
                    }

                    // 8. Capture
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            id: capBtn
                            width: 34; height: 34; radius: 17
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            color: capArea.pressed ? root.accentColor : root.buttonBg
                            SvgIcon {
                                anchors.centerIn: parent
                                iconName: "crop"
                                size: 16
                                color: "#ffffff"
                            }
                            MouseArea {
                                id: capArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.takeScreenCapture()
                            }
                        }
                        Text {
                            anchors.top: capBtn.bottom
                            anchors.topMargin: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 4
                            text: "Capture"
                            font.family: Typography.family
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            color: root.textMuted
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            // State B: Wi-Fi Networks Picker
            ColumnLayout {
                visible: root.activePicker === "wifi"
                anchors.fill: parent
                anchors.margins: 8
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    spacing: 4

                    Rectangle {
                        width: 20; height: 20; radius: 10; color: root.buttonBg
                        SvgIcon { anchors.centerIn: parent; iconName: "chevron.left"; size: 12; color: root.textPrimary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.activePicker = "" }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Wi-Fi Networks"
                        font.family: Typography.family; font.pixelSize: 11; font.weight: Font.DemiBold; color: root.textPrimary
                    }

                    Rectangle {
                        width: 20; height: 20; radius: 10; color: root.buttonBg
                        SvgIcon { anchors.centerIn: parent; iconName: "arrow.clockwise"; size: 12; color: root.textPrimary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.rescanWifi() }
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 3
                    model: root.wifiNetworks
                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width
                        height: 26
                        radius: 8
                        color: netMouse.pressed ? root.cardBorder : (modelData.inUse ? Qt.rgba(21/255, 121/255, 219/255, 0.2) : (netMouse.containsMouse ? root.buttonHoverBg : "transparent"))

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 6

                            SvgIcon {
                                iconName: "wifi"
                                size: 13
                                color: modelData.inUse ? root.accentColor : root.textPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.ssid
                                font.family: Typography.family; font.pixelSize: 10
                                font.weight: modelData.inUse ? Font.DemiBold : Font.Normal
                                color: modelData.inUse ? root.accentColor : root.textPrimary
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: netMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.connectWifi(modelData.ssid)
                        }
                    }
                }
            }

            // State C: Bluetooth Devices Picker
            ColumnLayout {
                visible: root.activePicker === "bluetooth"
                anchors.fill: parent
                anchors.margins: 8
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    spacing: 4

                    Rectangle {
                        width: 20; height: 20; radius: 10; color: root.buttonBg
                        SvgIcon { anchors.centerIn: parent; iconName: "chevron.left"; size: 12; color: root.textPrimary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.activePicker = "" }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Bluetooth Devices"
                        font.family: Typography.family; font.pixelSize: 11; font.weight: Font.DemiBold; color: root.textPrimary
                    }

                    Rectangle {
                        width: 20; height: 20; radius: 10; color: root.buttonBg
                        SvgIcon { anchors.centerIn: parent; iconName: "arrow.clockwise"; size: 12; color: root.textPrimary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.rescanBt() }
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 3
                    model: root.btDevices
                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width
                        height: 26
                        radius: 8
                        readonly property bool isConnected: (root.btDevice === modelData.name)
                        color: btMouse.pressed ? root.cardBorder : (isConnected ? Qt.rgba(21/255, 121/255, 219/255, 0.2) : (btMouse.containsMouse ? root.buttonHoverBg : "transparent"))

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 6

                            SvgIcon {
                                iconName: "bluetooth"
                                size: 13
                                color: isConnected ? root.accentColor : root.textPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                font.family: Typography.family; font.pixelSize: 10
                                font.weight: isConnected ? Font.DemiBold : Font.Normal
                                color: isConnected ? root.accentColor : root.textPrimary
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: btMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (isConnected) root.disconnectBt(modelData.mac);
                                else root.connectBt(modelData.mac);
                            }
                        }
                    }
                }
            }
        }

        // ==============================================================
        // COLUMN 2: Triple Sliders + Devices/Record + Stats Pills (Original 230px Compact)
        // ==============================================================
        ColumnLayout {
            Layout.preferredWidth: 230
            Layout.minimumWidth: 230
            Layout.maximumWidth: 230
            Layout.fillHeight: true
            spacing: 6

            // 1. Triple Sliders (Compact Proportional Height: 126px)
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 122
                Layout.minimumHeight: 122
                Layout.maximumHeight: 122
                spacing: 6

                // Brightness Slider
                Rectangle {
                    id: brightSlider
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 18
                    color: "#222224"
                    border.width: 1
                    border.color: root.cardBorder
                    clip: true

                    readonly property real frac: root.brightnessService ? root.brightnessService.brightness : 1.0

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: parent.height * brightSlider.frac
                        radius: 18
                        color: root.sliderFillColor
                    }

                    Text {
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String(Math.round(brightSlider.frac * 100))
                        font.family: Typography.family
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: brightSlider.frac >= 0.88 ? "#1c1c1e" : "#ffffff"
                    }

                    SvgIcon {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 10
                        anchors.horizontalCenter: parent.horizontalCenter
                        iconName: "sun.max.fill"
                        size: 16
                        color: brightSlider.frac >= 0.20 ? "#1c1c1e" : "#ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        preventStealing: true
                        function updateVal(mouse) {
                            var v = 1.0 - (mouse.y / brightSlider.height);
                            v = Math.max(0.05, Math.min(1.0, v));
                            if (root.brightnessService) root.brightnessService.setBrightness(v);
                        }
                        onPressed: mouse => updateVal(mouse)
                        onPositionChanged: mouse => { if (pressed) updateVal(mouse); }
                    }
                }

                // Volume Slider
                Rectangle {
                    id: volSlider
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 18
                    color: "#222224"
                    border.width: 1
                    border.color: root.cardBorder
                    clip: true

                    readonly property real frac: (root.audioService && root.audioService.volume !== undefined)
                        ? (root.audioService.muted ? 0.0 : root.audioService.volume) : 1.0

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: parent.height * volSlider.frac
                        radius: 18
                        color: root.sliderFillColor
                    }

                    Text {
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: (root.audioService && root.audioService.muted) ? "Mute" : String(Math.round(volSlider.frac * 100))
                        font.family: Typography.family
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: volSlider.frac >= 0.88 ? "#1c1c1e" : "#ffffff"
                    }

                    SvgIcon {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 10
                        anchors.horizontalCenter: parent.horizontalCenter
                        iconName: (root.audioService && root.audioService.muted) ? "speaker.slash.fill" : "speaker.wave.2.fill"
                        size: 16
                        color: volSlider.frac >= 0.20 ? "#1c1c1e" : "#ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        preventStealing: true
                        function updateVal(mouse) {
                            var v = 1.0 - (mouse.y / volSlider.height);
                            v = Math.max(0.0, Math.min(1.0, v));
                            if (root.audioService) root.audioService.setVolume(v);
                        }
                        onPressed: mouse => updateVal(mouse)
                        onPositionChanged: mouse => { if (pressed) updateVal(mouse); }
                        onDoubleClicked: if (root.audioService) root.audioService.toggleMute()
                    }
                }

                // Microphone Slider
                Rectangle {
                    id: micSlider
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 18
                    color: "#222224"
                    border.width: 1
                    border.color: root.cardBorder
                    clip: true

                    readonly property real frac: root.micMuted ? 0.0 : (root.micVolume / 100.0)

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: parent.height * micSlider.frac
                        radius: 18
                        color: root.sliderFillColor
                    }

                    Text {
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.micMuted ? "Mute" : String(Math.round(micSlider.frac * 100))
                        font.family: Typography.family
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: micSlider.frac >= 0.88 ? "#1c1c1e" : "#ffffff"
                    }

                    SvgIcon {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 10
                        anchors.horizontalCenter: parent.horizontalCenter
                        iconName: root.micMuted ? "mic.slash.fill" : "mic.fill"
                        size: 16
                        color: micSlider.frac >= 0.20 ? "#1c1c1e" : "#ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        preventStealing: true
                        function updateVal(mouse) {
                            var v = (1.0 - (mouse.y / micSlider.height)) * 100;
                            root.setMicVolume(v);
                        }
                        onPressed: mouse => updateVal(mouse)
                        onPositionChanged: mouse => { if (pressed) updateVal(mouse); }
                        onDoubleClicked: root.toggleMicMute()
                    }
                }
            }

            // 2. Devices & Record Action Cards (Compact Height: 46px)
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                Layout.minimumHeight: 42
                Layout.maximumHeight: 42
                spacing: 6

                // Devices Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 14
                    color: root.cardBg
                    border.width: 1
                    border.color: root.cardBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 6

                        Rectangle {
                            width: 30; height: 30; radius: 15
                            color: "#222224"
                            SvgIcon { anchors.centerIn: parent; iconName: "hifispeaker"; size: 14; color: "#ffffff" }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                text: "Devices"
                                font.family: Typography.family; font.pixelSize: 10; font.weight: Font.DemiBold; color: "#ffffff"
                            }
                            Text {
                                Layout.fillWidth: true
                                text: (root.audioService && root.audioService.defaultSinkDesc) ? root.audioService.defaultSinkDesc : "500 Series Audio"
                                font.family: Typography.family; font.pixelSize: 9; color: "#8e8e93"; elide: Text.ElideRight
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["pavucontrol"])
                    }
                }

                // Record Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 14
                    color: root.cardBg
                    border.width: 1
                    border.color: root.cardBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 6

                        Rectangle {
                            width: 30; height: 30; radius: 15
                            color: "#222224"
                            SvgIcon { anchors.centerIn: parent; iconName: "circle.circle"; size: 14; color: "#ff453a" }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                text: "Record"
                                font.family: Typography.family; font.pixelSize: 10; font.weight: Font.DemiBold; color: "#ffffff"
                            }
                            Text {
                                text: "With sound"
                                font.family: Typography.family; font.pixelSize: 9; color: "#8e8e93"
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["bash", "-c", "gpu-screen-recorder-gtk 2>/dev/null || wf-recorder -f \"$HOME/Videos/recording_$(date +%s).mp4\" 2>/dev/null"])
                    }
                }
            }

            // 3. Stats Pills (Compact Height: 32px)
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                Layout.minimumHeight: 30
                Layout.maximumHeight: 30
                spacing: 6

                // Battery Pill
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 12
                    color: (root.sysService && root.sysService.isCharging) ? Qt.rgba(46/255, 204/255, 113/255, 0.12) : root.cardBg
                    border.width: 1
                    border.color: (root.sysService && root.sysService.isCharging) ? Qt.rgba(46/255, 204/255, 113/255, 0.35) : root.cardBorder

                    RowLayout {
                        anchors.centerIn: parent; spacing: 4
                        SvgIcon {
                            iconName: (root.sysService && root.sysService.isCharging) ? "battery.100.bolt" : "battery.100"
                            size: 13
                            color: "#30d158"
                        }
                        Text {
                            text: (root.sysService ? root.sysService.batteryPercent : 41) + "%"
                            font.family: Typography.family
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                        }
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["bash", "-c", "powertop 2>/dev/null"])
                    }
                }

                // CPU Pill
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 12
                    color: root.cardBg
                    border.width: 1
                    border.color: root.cardBorder

                    RowLayout {
                        anchors.centerIn: parent; spacing: 4
                        SvgIcon {
                            iconName: "cpu"
                            size: 13
                            color: "#ffffff"
                        }
                        Text {
                            text: (root.sysService ? Math.round(root.sysService.cpuUsage) : 61) + "%"
                            font.family: Typography.family
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                        }
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["bash", "-c", "btop 2>/dev/null || htop 2>/dev/null || mission-center 2>/dev/null"])
                    }
                }

                // RAM Pill
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 12
                    color: root.cardBg
                    border.width: 1
                    border.color: root.cardBorder

                    RowLayout {
                        anchors.centerIn: parent; spacing: 4
                        SvgIcon {
                            iconName: "memorychip"
                            size: 13
                            color: "#ffffff"
                        }
                        Text {
                            text: (root.sysService ? Math.round(root.sysService.ramUsage) : 23) + "%"
                            font.family: Typography.family
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                        }
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["bash", "-c", "btop 2>/dev/null || htop 2>/dev/null || mission-center 2>/dev/null"])
                    }
                }
            }
        }

        // ==============================================================
        // COLUMN 3: Right Section (Header + 160x160 Square Media + 160px Notifications)
        // ==============================================================
        ColumnLayout {
            Layout.preferredWidth: 160
            Layout.minimumWidth: 160
            Layout.maximumWidth: 160
            Layout.fillHeight: true
            spacing: 6

            // 1. Header (Height: 22px, Width: 160px)
            RowLayout {
                Layout.preferredWidth: 160
                Layout.minimumWidth: 160
                Layout.maximumWidth: 160
                Layout.preferredHeight: 22
                spacing: 4

                // Date
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    RowLayout {
                        spacing: 2
                        Text { text: Qt.formatDate(new Date(), "ddd"); font.family: Typography.family; font.pixelSize: 11; font.weight: Font.Bold; color: "#ffffff" }
                        Text { text: Qt.formatDate(new Date(), "d"); font.family: Typography.family; font.pixelSize: 11; font.weight: Font.Bold; color: root.accentColor }
                    }
                    Text { text: Qt.formatDate(new Date(), "MMM yyyy"); font.family: Typography.family; font.pixelSize: 8; color: "#8e8e93" }
                }

                // 4 Outlined Action Icons Pill (Compact: 88px)
                Rectangle {
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: 88
                    radius: 11
                    color: root.cardBg
                    border.width: 1
                    border.color: root.cardBorder

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 2

                        Rectangle {
                            width: 18; height: 18; radius: 9; color: "transparent"
                            SvgIcon { anchors.centerIn: parent; iconName: "square.grid.2x2"; size: 11; color: "#ffffff"; fill: false }
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.galleryClicked()
                            }
                        }

                        Rectangle {
                            width: 18; height: 18; radius: 9; color: "transparent"
                            SvgIcon { anchors.centerIn: parent; iconName: "lock"; size: 11; color: "#ffffff"; fill: false }
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["bash", "-c", "hyprlock 2>/dev/null || loginctl lock-session"])
                            }
                        }

                        Rectangle {
                            width: 18; height: 18; radius: 9; color: "transparent"
                            SvgIcon { anchors.centerIn: parent; iconName: "gearshape"; size: 11; color: "#ffffff"; fill: false }
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["/media/NewVolume/Atoll for linux/bin/atoll", "settings"])
                            }
                        }

                        Rectangle {
                            width: 18; height: 18; radius: 9; color: "transparent"
                            SvgIcon { anchors.centerIn: parent; iconName: "power"; size: 11; color: "#ffffff"; fill: false }
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["bash", "-c", "wlogout 2>/dev/null || ryoku-shell session 2>/dev/null || hyprctl dispatch exit"])
                            }
                        }
                    }
                }
            }

            // 2. Square Media Player Card (Exact 160x160 Square)
            Rectangle {
                Layout.preferredWidth: 160
                Layout.minimumWidth: 160
                Layout.maximumWidth: 160
                Layout.preferredHeight: 160
                Layout.minimumHeight: 160
                Layout.maximumHeight: 160
                radius: 18
                color: root.cardBg
                border.width: 1
                border.color: root.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    // Top Row: Album Art + Track Title + Subtitle + AirPlay
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            width: 36; height: 36; radius: 8
                            color: "#222224"
                            clip: true
                            border.width: 1
                            border.color: root.cardBorder

                            Image {
                                anchors.fill: parent
                                source: (root.mprisService && root.mprisService.artUrl) ? root.mprisService.artUrl : ""
                                fillMode: Image.PreserveAspectCrop
                                visible: source != ""
                            }
                            SvgIcon {
                                anchors.centerIn: parent
                                iconName: "music"
                                size: 15
                                color: root.textMuted
                                visible: !root.mprisService || !root.mprisService.artUrl
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.mprisService) root.mprisService.focusActivePlayer()
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: (root.mprisService && root.mprisService.trackTitle) ? root.mprisService.trackTitle : "No Media"
                                font.family: Typography.family; font.pixelSize: 10; font.weight: Font.DemiBold; color: "#ffffff"
                                elide: Text.ElideRight
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.mprisService) root.mprisService.focusActivePlayer()
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: (root.mprisService && root.mprisService.trackArtist) ? root.mprisService.trackArtist : "Atoll"
                                font.family: Typography.family; font.pixelSize: 8; color: "#8e8e93"
                                elide: Text.ElideRight
                            }
                        }

                        SvgIcon {
                            iconName: "airplayaudio"
                            size: 14
                            color: "#8e8e93"
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Scrubber
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Item {
                            id: scrubberArea
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            property bool isDraggingSeek: false
                            property real dragFraction: 0.0
                            readonly property real currentFrac: isDraggingSeek ? dragFraction : (root.mprisService && root.mprisService.progress !== undefined ? root.mprisService.progress : 0)

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 3
                                radius: 1.5
                                color: "#2a2a2c"

                                Rectangle {
                                    width: Math.max(0, Math.min(parent.width, parent.width * scrubberArea.currentFrac))
                                    height: parent.height
                                    radius: 1.5
                                    color: "#ffffff"
                                }
                            }

                            Rectangle {
                                width: 6; height: 6; radius: 3
                                color: "#ffffff"
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(parent.width - width, (parent.width * scrubberArea.currentFrac) - (width / 2)))
                                visible: scrubberArea.isDraggingSeek || scrubMouse.containsMouse
                            }

                            MouseArea {
                                id: scrubMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                function updateDrag(mouse) {
                                    scrubberArea.dragFraction = Math.max(0.0, Math.min(1.0, mouse.x / width));
                                }
                                onPressed: mouse => {
                                    scrubberArea.isDraggingSeek = true;
                                    updateDrag(mouse);
                                }
                                onPositionChanged: mouse => {
                                    if (pressed) updateDrag(mouse);
                                }
                                onReleased: mouse => {
                                    if (scrubberArea.isDraggingSeek) {
                                        updateDrag(mouse);
                                        if (root.mprisService) root.mprisService.seek(scrubberArea.dragFraction);
                                        scrubberArea.isDraggingSeek = false;
                                    }
                                }
                                onCanceled: scrubberArea.isDraggingSeek = false
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: {
                                    if (scrubberArea.isDraggingSeek && root.mprisService && root.mprisService.length) {
                                        return root.formatTime(scrubberArea.dragFraction * root.mprisService.length);
                                    }
                                    return (root.mprisService && root.mprisService.position !== undefined) ? root.formatTime(root.mprisService.position) : "0:00";
                                }
                                font.family: Typography.family; font.pixelSize: 8; color: "#8e8e93"
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: (root.mprisService && root.mprisService.length) ? root.formatTime(root.mprisService.length) : "0:01"
                                font.family: Typography.family; font.pixelSize: 8; color: "#8e8e93"
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Transport Bar (Centered & Compact for 160x160 Square Layout)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Item { Layout.fillWidth: true }

                        SvgIcon {
                            iconName: "shuffle"
                            size: 12
                            color: (root.mprisService && root.mprisService.shuffleActive) ? root.accentColor : "#8e8e93"
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.mprisService) root.mprisService.toggleShuffle()
                            }
                        }

                        SvgIcon {
                            iconName: "backward.fill"
                            size: 13
                            color: "#ffffff"
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.mprisService) root.mprisService.previous()
                            }
                        }

                        Rectangle {
                            width: 30; height: 30; radius: 15
                            color: "#242426"
                            SvgIcon {
                                anchors.centerIn: parent
                                iconName: (root.mprisService && root.mprisService.isPlaying) ? "pause.fill" : "play.fill"
                                size: 13
                                color: "#ffffff"
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.mprisService) root.mprisService.playPause()
                            }
                        }

                        SvgIcon {
                            iconName: "forward.fill"
                            size: 13
                            color: "#ffffff"
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.mprisService) root.mprisService.next()
                            }
                        }

                        SvgIcon {
                            iconName: (root.mprisService && root.mprisService.loopingOne) ? "repeat.1" : "repeat"
                            size: 12
                            color: (root.mprisService && root.mprisService.looping) ? root.accentColor : "#8e8e93"
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.mprisService) root.mprisService.cycleLoop()
                            }
                        }

                        Item { Layout.fillWidth: true }
                    }
                }
            }

            // 3. Notifications Pill (Exact 160px width, matches Media Player length)
            Rectangle {
                Layout.preferredWidth: 160
                Layout.minimumWidth: 160
                Layout.maximumWidth: 160
                Layout.preferredHeight: 32
                Layout.minimumHeight: 32
                Layout.maximumHeight: 32
                radius: 12
                color: root.cardBg
                border.width: 1
                border.color: root.cardBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10

                    RowLayout {
                        spacing: 5
                        SvgIcon { iconName: "bell"; size: 12; color: "#ffffff"; fill: false }
                        Text { text: "Notifications"; font.family: Typography.family; font.pixelSize: 9; font.weight: Font.DemiBold; color: "#ffffff" }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: (root.notifService && root.notifService.hasActiveNotification)
                            ? (root.notifService.appName + ": " + root.notifService.summary) : "All caught up"
                        font.family: Typography.family; font.pixelSize: 8; color: "#8e8e93"
                        elide: Text.ElideRight
                        Layout.maximumWidth: 55
                    }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.notifService && root.notifService.hasActiveNotification) root.notifService.dismiss();
                        else Quickshell.execDetached(["bash", "-c", "swaync-client -t -sw 2>/dev/null"]);
                    }
                }
            }
        }
    }
}