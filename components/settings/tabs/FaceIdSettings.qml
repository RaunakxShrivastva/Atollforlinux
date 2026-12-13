import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
import ".."

// Unified Glance Face ID tab inside Atoll Settings (one tab, zero extra windows).
// Enrollment expands Atoll's own Notch directly via `Settings.faceEnrollRequested`.
ColumnLayout {
    id: root
    spacing: 12

    readonly property string repoDir: decodeURIComponent(String(Quickshell.shellDir).replace(/^file:\/\//, ""))

    property var cfg: ({
        face_unlock_enabled: true,
        fingerprint_unlock_enabled: true,
        match_threshold: 0.63,
        liveness_mode: "light",
        edge_light_enabled: true,
        edge_light_sensitivity: "normal",
        trusted_ssids: [],
        trusted_places_enabled: false,
        places_show_lock_notice: true,
        trigger_on_wake: true,
        trigger_on_lock: true,
        trigger_on_space: false,
        farther_distance: false,
        play_unlock_sound: true,
        animation_color: "#3499FF",
        unlock_animation_style: "original",
        default_camera_index: 0,
        builtin_display_camera_index: -1,
        external_display_camera_index: -1,
        preferred_display_name: "Main Display",
        auto_lock_days: 30
    })
    property var identities: []
    property var enrolledFingers: []
    property string activeWifi: ""
    property var cameras: [{ index: 0, name: "Default Camera (/dev/video0)" }]
    property string newIdentityName: Quickshell.env("USER") || "User"
    property string editingIdentityId: ""
    property bool confirmClear: false

    // 5-tap About icon Easter egg -> inline Face Lab
    property int aboutTapCount: 0
    property double lastAboutTapMs: 0
    property bool faceLabUnlocked: false
    property bool faceLabRunning: false
    property bool labFaceDetected: false
    property real labSimilarity: 0
    property string labMatchedName: ""
    property real labLivenessScore: 0
    property bool labLivenessPassed: false
    property real labLuminance: 0
    property bool labIsLowLight: false
    property real labFps: 0

    function runCli(args) {
        if (cliProc.running) cliProc.running = false;
        cliProc.command = [root.repoDir + "/.venv/bin/python", "-m", "backend.glance_cli"].concat(args);
        cliProc.running = true;
    }

    function setCfg(patch) {
        var next = Object.assign({}, root.cfg);
        for (var k in patch) next[k] = patch[k];
        root.cfg = next;
        runCli(["set-config", JSON.stringify(patch)]);
    }

    function enrollUnderNotch() {
        var clean = (newIdentityName || "").trim() || "User";
        Settings.faceEnrollRequested(clean);
        refreshTimer.restart();
    }

    Component.onCompleted: runCli(["get-all"])

    Timer {
        id: refreshTimer
        interval: 2500
        repeat: true
        running: root.visible
        onTriggered: if (!cliProc.running) root.runCli(["get-all"])
    }

    Process {
        id: cliProc
        running: false
        workingDirectory: root.repoDir
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(text.trim());
                    if (data.config) {
                        root.cfg = data.config;
                        Settings.set("glanceFaceEnabled", data.config.face_unlock_enabled !== false);
                        Settings.set("glanceFingerprintEnabled", data.config.fingerprint_unlock_enabled !== false);
                    }
                    if (data.identities) root.identities = data.identities;
                    if (data.enrolledFingers) root.enrolledFingers = data.enrolledFingers;
                    root.activeWifi = data.activeWifi || "";
                    if (data.cameras && data.cameras.length > 0) root.cameras = data.cameras;
                } catch (e) {}
            }
        }
    }

    Process {
        id: faceLabProc
        running: root.faceLabRunning
        workingDirectory: root.repoDir
        command: [root.repoDir + "/.venv/bin/python", "-m", "backend.glance_cli", "facelab-stdio"]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var m = JSON.parse(line);
                    if (m.event === "metrics") {
                        root.labFaceDetected = !!m.faceDetected;
                        root.labSimilarity = Number(m.similarity || 0);
                        root.labMatchedName = m.matchedName || "";
                        root.labLivenessScore = Number(m.livenessScore || 0);
                        root.labLivenessPassed = !!m.livenessPassed;
                        root.labLuminance = Number(m.luminance || 0);
                        root.labIsLowLight = !!m.isLowLight;
                        root.labFps = Number(m.fps || 0);
                    }
                } catch (e) {}
            }
        }
    }

    // ---------------------------------------------------------
    // 0. BIOMETRIC METHODS (Face Unlock & Fingerprint toggles)
    // ---------------------------------------------------------
    FormSection {
        Layout.fillWidth: true
        title: "Biometric Unlock Methods"

        FormRow {
            label: "Face Unlock (Glance)"
            description: "Unlock with your webcam and 512-dim ArcFace recognition."
            FormToggle {
                checked: root.cfg.face_unlock_enabled !== false
                onToggled: (v) => {
                    Settings.set("glanceFaceEnabled", v);
                    root.setCfg({ face_unlock_enabled: v });
                }
            }
        }
        FormRow {
            label: "Fingerprint Unlock (fprintd)"
            description: "Scan your enrolled finger on the lock screen alongside or instead of Face Unlock."
            FormToggle {
                checked: root.cfg.fingerprint_unlock_enabled !== false
                onToggled: (v) => {
                    Settings.set("glanceFingerprintEnabled", v);
                    root.setCfg({ fingerprint_unlock_enabled: v });
                }
            }
        }
    }

    // ---------------------------------------------------------
    // 0b. FINGERPRINT (visible when Fingerprint Unlock is ON)
    // ---------------------------------------------------------
    FormSection {
        Layout.fillWidth: true
        visible: root.cfg.fingerprint_unlock_enabled !== false
        title: "Fingerprint Sensor (Goodix 27c6:581a)"

        FormRow {
            label: "Enrolled fingers"
            description: root.enrolledFingers.length > 0
                ? ("Active: " + root.enrolledFingers.join(", "))
                : "No fingers enrolled yet — run `fprintd-enroll` in terminal."
            Button {
                text: "Refresh"
                onClicked: root.runCli(["get-all"])
            }
        }
    }

    // ---------------------------------------------------------
    // 1. IDENTITIES + ENROLL UNDER NOTCH
    // ---------------------------------------------------------
    FormSection {
        Layout.fillWidth: true
        visible: root.cfg.face_unlock_enabled !== false
        title: "Enrolled Faces (Under-Notch Registration)"

        FormRow {
            label: "Enroll new face"
            description: "Expands the top notch for 9-direction camera registration without opening extra windows."
            RowLayout {
                spacing: 8
                TextField {
                    Layout.preferredWidth: 130
                    text: root.newIdentityName
                    placeholderText: "Name"
                    color: Colors.white
                    onTextEdited: root.newIdentityName = text
                }
                Button {
                    text: "+ Enroll Under Notch"
                    onClicked: root.enrollUnderNotch()
                }
            }
        }

        Repeater {
            model: root.identities
            delegate: FormRow {
                id: identRow
                required property var modelData
                label: modelData.name
                description: modelData.sampleCount + "/9 encrypted ArcFace angles"
                RowLayout {
                    spacing: 8
                    TextField {
                        visible: root.editingIdentityId === identRow.modelData.id
                        text: identRow.modelData.name
                        Layout.preferredWidth: 110
                        onAccepted: {
                            root.runCli(["rename-identity", identRow.modelData.id, text]);
                            root.editingIdentityId = "";
                        }
                    }
                    Button {
                        text: root.editingIdentityId === identRow.modelData.id ? "Cancel" : "Rename"
                        onClicked: root.editingIdentityId = (root.editingIdentityId === identRow.modelData.id) ? "" : identRow.modelData.id
                    }
                    FormToggle {
                        checked: identRow.modelData.enabled
                        onToggled: (v) => root.runCli(["toggle-identity", identRow.modelData.id, v ? "1" : "0"])
                    }
                    Button {
                        text: "Delete"
                        onClicked: root.runCli(["delete-identity", identRow.modelData.id])
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------
    // 2. UNLOCK & TRIGGERS
    // ---------------------------------------------------------
    FormSection {
        Layout.fillWidth: true
        visible: root.cfg.face_unlock_enabled !== false
        title: "Unlock & Triggers"

        FormRow {
            label: "On Wake"
            description: "Start Face ID scan automatically when display wakes."
            FormToggle {
                checked: root.cfg.trigger_on_wake !== false
                onToggled: (v) => {
                    if (!v && !root.cfg.trigger_on_lock && !root.cfg.trigger_on_space) return;
                    root.setCfg({ trigger_on_wake: v });
                }
            }
        }
        FormRow {
            label: "On Lock"
            description: "Start Face ID scan immediately when lock overlay opens."
            FormToggle {
                checked: root.cfg.trigger_on_lock !== false
                onToggled: (v) => {
                    if (!v && !root.cfg.trigger_on_wake && !root.cfg.trigger_on_space) return;
                    root.setCfg({ trigger_on_lock: v });
                }
            }
        }
        FormRow {
            label: "On Spacebar"
            description: "Trigger scan when pressing Space on the lock screen."
            FormToggle {
                checked: !!root.cfg.trigger_on_space
                onToggled: (v) => {
                    if (!v && !root.cfg.trigger_on_wake && !root.cfg.trigger_on_lock) return;
                    root.setCfg({ trigger_on_space: v });
                }
            }
        }
        FormRow {
            label: "Similarity threshold (" + Number(root.cfg.match_threshold || 0.63).toFixed(2) + ")"
            description: "0.58 Less strict · 0.63 Default · 0.68 More strict"
            FormSlider {
                from: 0.50
                to: 0.80
                step: 0.01
                value: Number(root.cfg.match_threshold || 0.63)
                valueText: Number(root.cfg.match_threshold || 0.63).toFixed(2)
                onMoved: (val) => root.setCfg({ match_threshold: Math.round(val * 100) / 100 })
            }
        }
        FormRow {
            label: "Farther detection distance"
            description: "Allow recognition when sitting farther from the webcam."
            FormToggle {
                checked: !!root.cfg.farther_distance
                onToggled: (v) => root.setCfg({ farther_distance: v })
            }
        }
        FormRow {
            label: "Unlock sound"
            FormToggle {
                checked: root.cfg.play_unlock_sound !== false
                onToggled: (v) => root.setCfg({ play_unlock_sound: v })
            }
        }
    }

    // ---------------------------------------------------------
    // 3. LIVENESS
    // ---------------------------------------------------------
    FormSection {
        Layout.fillWidth: true
        visible: root.cfg.face_unlock_enabled !== false
        title: "Liveness Anti-Spoofing"

        FormRow {
            label: "Liveness mode"
            description: root.cfg.liveness_mode === "off"
                ? "Off: Disables anti-spoof checks for fastest unlock."
                : root.cfg.liveness_mode === "heavy"
                ? "Heavy: 3D landmark parallax + screen glare & bezel anti-spoof."
                : "Light: Natural blink and subtle head micro-movement check."
            FormSegmented {
                options: [
                    { value: "off",   label: "Off" },
                    { value: "light", label: "Light" },
                    { value: "heavy", label: "Heavy" }
                ]
                value: root.cfg.liveness_mode || "light"
                onSelected: (v) => root.setCfg({ liveness_mode: v })
            }
        }
    }

    // ---------------------------------------------------------
    // 4. APPEARANCE & EDGE LIGHT
    // ---------------------------------------------------------
    FormSection {
        Layout.fillWidth: true
        visible: root.cfg.face_unlock_enabled !== false
        title: "Appearance & Edge Light"

        FormRow {
            label: "Notch unlock style"
            description: "Original drops down into the rounded Face ID square; Minimal flanks the closed notch."
            FormSegmented {
                options: [
                    { value: "original", label: "Original" },
                    { value: "minimal",  label: "Minimal" }
                ]
                value: root.cfg.unlock_animation_style || "original"
                onSelected: (v) => {
                    Settings.set("glanceUnlockStyle", v);
                    root.setCfg({ unlock_animation_style: v });
                }
            }
        }
        FormRow {
            label: "Animation accent color"
            Row {
                spacing: 8
                Repeater {
                    model: ["#3499FF", "#30D158", "#BF5AF2", "#FF9F0A", "#FF375F", "#FFFFFF"]
                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool picked: (root.cfg.animation_color || "#3499FF").toUpperCase() === modelData
                        width: 24
                        height: 24
                        radius: 12
                        color: modelData
                        border.width: picked ? 2.5 : 1
                        border.color: picked ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.25)
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setCfg({ animation_color: modelData })
                        }
                    }
                }
            }
        }
        FormRow {
            label: "Edge Light auto-trigger"
            description: "Softly glow screen edges on lock overlay when ambient light is dark."
            FormToggle {
                checked: root.cfg.edge_light_enabled !== false
                onToggled: (v) => root.setCfg({ edge_light_enabled: v })
            }
        }
        FormRow {
            label: "Edge Light sensitivity"
            FormSegmented {
                options: [
                    { value: "normal", label: "Normal" },
                    { value: "sensitive", label: "Sensitive" }
                ]
                value: root.cfg.edge_light_sensitivity || "normal"
                onSelected: (v) => root.setCfg({ edge_light_sensitivity: v, edge_light_threshold: v === "sensitive" ? 0.36 : 0.28 })
            }
        }
    }

    // ---------------------------------------------------------
    // 5. TRUSTED PLACES (WI-FI)
    // ---------------------------------------------------------
    FormSection {
        Layout.fillWidth: true
        title: "Trusted Places"

        FormRow {
            label: "Enable Trusted Places"
            description: "Pause Face ID outside your trusted Wi-Fi SSIDs."
            FormToggle {
                checked: !!root.cfg.trusted_places_enabled
                onToggled: (v) => root.setCfg({ trusted_places_enabled: v })
            }
        }
        FormRow {
            label: "Show paused notice on lock screen"
            FormToggle {
                checked: root.cfg.places_show_lock_notice !== false
                onToggled: (v) => root.setCfg({ places_show_lock_notice: v })
            }
        }
        FormRow {
            label: "Add Wi-Fi SSID"
            description: root.activeWifi ? ("Connected: " + root.activeWifi) : "No active Wi-Fi detected"
            RowLayout {
                spacing: 6
                Button {
                    text: "Add Current"
                    enabled: root.activeWifi.length > 0
                    onClicked: root.runCli(["add-current-wifi"])
                }
                TextField {
                    id: manualSsid
                    Layout.preferredWidth: 110
                    placeholderText: "SSID..."
                    onAccepted: {
                        if (text.trim().length > 0) {
                            root.runCli(["add-ssid", text.trim()]);
                            text = "";
                        }
                    }
                }
                Button {
                    text: "Add"
                    onClicked: {
                        if (manualSsid.text.trim().length > 0) {
                            root.runCli(["add-ssid", manualSsid.text.trim()]);
                            manualSsid.text = "";
                        }
                    }
                }
            }
        }
        Repeater {
            model: root.cfg.trusted_ssids || []
            delegate: FormRow {
                required property string modelData
                label: modelData
                Button {
                    text: "Remove"
                    onClicked: root.runCli(["remove-ssid", modelData])
                }
            }
        }
    }

    // ---------------------------------------------------------
    // 6. CAMERA & DISPLAY
    // ---------------------------------------------------------
    FormSection {
        Layout.fillWidth: true
        visible: root.cfg.face_unlock_enabled !== false
        title: "Camera & Display"

        FormRow {
            label: "Default webcam"
            FormPicker {
                options: root.cameras.map(function(c) { return { value: String(c.index), label: c.name }; })
                value: String(root.cfg.default_camera_index || 0)
                onSelected: (v) => root.setCfg({ default_camera_index: parseInt(v, 10) })
            }
        }
        FormRow {
            label: "Built-in display camera"
            FormPicker {
                options: [{ value: "-1", label: "Use Default" }].concat(root.cameras.map(function(c) { return { value: String(c.index), label: c.name }; }))
                value: String(root.cfg.builtin_display_camera_index !== undefined ? root.cfg.builtin_display_camera_index : -1)
                onSelected: (v) => root.setCfg({ builtin_display_camera_index: parseInt(v, 10) })
            }
        }
        FormRow {
            label: "External display camera"
            FormPicker {
                options: [{ value: "-1", label: "Use Default" }].concat(root.cameras.map(function(c) { return { value: String(c.index), label: c.name }; }))
                value: String(root.cfg.external_display_camera_index !== undefined ? root.cfg.external_display_camera_index : -1)
                onSelected: (v) => root.setCfg({ external_display_camera_index: parseInt(v, 10) })
            }
        }
    }

    // ---------------------------------------------------------
    // 7. SECURITY & DATA
    // ---------------------------------------------------------
    FormSection {
        Layout.fillWidth: true
        title: "Security & Data"

        FormRow {
            label: "Auto-lock idle timer"
            FormSegmented {
                options: [
                    { value: "7",  label: "7d" },
                    { value: "14", label: "14d" },
                    { value: "30", label: "30d" },
                    { value: "0",  label: "Never" }
                ]
                value: String(root.cfg.auto_lock_days !== undefined ? root.cfg.auto_lock_days : 30)
                onSelected: (v) => root.setCfg({ auto_lock_days: parseInt(v, 10) })
            }
        }
        FormRow {
            label: "Clear All Data"
            description: "Wipes encrypted face embeddings, keyring key, and settings."
            RowLayout {
                spacing: 6
                Button {
                    visible: !root.confirmClear
                    text: "Clear All Data"
                    onClicked: root.confirmClear = true
                }
                Button {
                    visible: root.confirmClear
                    text: "Confirm Wipe"
                    onClicked: {
                        root.runCli(["clear-all"]);
                        root.confirmClear = false;
                    }
                }
                Button {
                    visible: root.confirmClear
                    text: "Cancel"
                    onClicked: root.confirmClear = false
                }
            }
        }
    }

    // ---------------------------------------------------------
    // 8. ABOUT + 5-TAP FACE LAB
    // ---------------------------------------------------------
    FormSection {
        Layout.fillWidth: true
        visible: root.cfg.face_unlock_enabled !== false
        title: "About Glance-Linux"

        FormRow {
            label: "Glance Face ID (Atoll Integrated)"
            description: "Click the Face ID icon 5 times to unlock live Face Lab metrics."
            Rectangle {
                width: 44
                height: 44
                radius: 12
                color: "#1B1D24"
                border.width: 1
                border.color: Qt.rgba(0.2, 0.6, 1.0, 0.45)

                Shape {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: "#3499FF"; strokeWidth: 2.2; capStyle: ShapePath.RoundCap; fillColor: "transparent"
                        startX: 7; startY: 7; PathLine { x: 7; y: 11 }
                    }
                    ShapePath {
                        strokeColor: "#3499FF"; strokeWidth: 2.2; capStyle: ShapePath.RoundCap; fillColor: "transparent"
                        startX: 17; startY: 7; PathLine { x: 17; y: 11 }
                    }
                    ShapePath {
                        strokeColor: "#3499FF"; strokeWidth: 2.2; capStyle: ShapePath.RoundCap; fillColor: "transparent"
                        startX: 6.5; startY: 16; PathQuad { x: 17.5; y: 16; controlX: 12; controlY: 21 }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var now = Date.now();
                        if ((now - root.lastAboutTapMs) > 1500) root.aboutTapCount = 0;
                        root.lastAboutTapMs = now;
                        root.aboutTapCount += 1;
                        if (root.aboutTapCount >= 5) {
                            root.faceLabUnlocked = true;
                            root.aboutTapCount = 0;
                        }
                    }
                }
            }
        }
    }

    FormSection {
        Layout.fillWidth: true
        visible: root.faceLabUnlocked && root.cfg.face_unlock_enabled !== false
        title: "Face Lab (Live Debug)"

        FormRow {
            label: "Live camera metrics"
            description: "Detected: " + (root.labFaceDetected ? ("Yes (" + (root.labMatchedName || "Unknown") + ")") : "No")
                + "  |  Sim: " + root.labSimilarity.toFixed(3)
                + "  |  Live: " + root.labLivenessScore.toFixed(2) + (root.labLivenessPassed ? " OK" : "")
                + "  |  Luma: " + root.labLuminance.toFixed(3) + (root.labIsLowLight ? " (Low)" : "")
                + "  |  FPS: " + root.labFps.toFixed(1)
            Button {
                text: root.faceLabRunning ? "Stop Lab" : "Start Lab"
                onClicked: root.faceLabRunning = !root.faceLabRunning
            }
        }
    }
}
