import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import Quickshell.Services.Pam
import Quickshell.Io
import "../../../services"
import "../../../qml/overlay" as GlanceOverlay

PanelWindow {
    id: win

    property var hub: null
    readonly property bool faceEnabled: Settings.values.glanceFaceEnabled !== false
    readonly property bool fingerprintEnabled: Settings.values.glanceFingerprintEnabled !== false
    property bool faceIdMode: false
    property string faceIdState: "idle"
    property string fprintState: "idle"  // "idle" | "scanning" | "matched" | "nomatch"
    signal faceIdStateUpdated(string state)
    signal closeRequested()

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "atoll-maclock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    Item {
        id: ls
        anchors.fill: parent
        focus: true

        readonly property real u: Math.max(0.6, height / 1200)
        readonly property string fam: (hub && hub.boldFontFamily) ? hub.boldFontFamily : "Open Runde"
        readonly property bool hasNunito: Qt.fontFamilies().indexOf("Nunito") >= 0
        readonly property string ckFamily: hasNunito ? "Nunito" : fam
        property date now: new Date()
        property bool shown: false
        property bool leaving: false
        property bool artMode: false
        property string mediaSlot: "top"

        // Auth state (real Linux password via PAM /etc/pam.d/hyprlock)
        readonly property string userName: Quickshell.env("USER") || "User"
        property string avatarPath: ""
        property string pass: ""
        property bool busy: false
        property int fails: 0
        property string message: ""
        property bool engaged: false
        property bool capsLock: false
        property bool enterHeld: false

        readonly property string wallPath: {
            if (!win.hub || !win.hub.wallpaperMap) return "";
            var map = win.hub.wallpaperMap;
            var scr = win.screen ? win.screen.name : "";
            var p = (scr && map["wallpaper.monitors." + scr]) || map["wallpaper.last"] || map["wallpaper.default"] || "";
            if (!p) return "";
            return p.indexOf("://") === -1 ? ("file://" + p) : p;
        }

        readonly property var player: {
            var ps = Mpris.players.values, best = null;
            for (var i = 0; i < ps.length; i++) {
                if (ps[i] && ps[i].isPlaying) return ps[i];
                if (!best && ps[i] && ps[i].trackTitle) best = ps[i];
            }
            return best;
        }
        readonly property bool hasMedia: player !== null && player !== undefined && (player.trackTitle || "") !== ""

        property real artT: (artMode && hasMedia && !leaving) ? 1 : 0
        Behavior on artT { NumberAnimation { id: artAnim; duration: 650; easing.type: Easing.OutQuint } }
        readonly property bool npAnimating: artAnim.running
        function clamp01(v) { return Math.max(0, Math.min(1, v)); }
        function squishK(px) { return Math.min(1, px / (70 * u)); }

        readonly property int ckWeight: 680
        readonly property bool ckGlass: true
        readonly property real ckIntensity: 0.6
        readonly property color ckTint: "#FFFFFF"
        readonly property real squash: artT
        readonly property real ckBase: 176
        readonly property real clockPx: ckBase * (1 - 0.46 * squash) * u
        readonly property real clockWght: Math.max(100, Math.min(1000, ckWeight - 80 * squash * (ckWeight / 680)))
        readonly property real panelRoom: Math.max(0, artT) * (media.width + 24 * u)

        readonly property real pressTop: media.dragging ? Math.max(0, media.slotTop - (media.base + media.dragOff)) : 0
        readonly property real pressBottom: media.dragging ? Math.max(0, (media.base + media.dragOff) - media.slotBottom) : 0

        HoverHandler { id: lightHover }
        property real lightX: -0.6
        property real lightY: -0.8
        Behavior on lightX { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
        Behavior on lightY { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
        Timer {
            interval: 80; repeat: true; running: lightHover.hovered && ls.shown && !ls.leaving
            onTriggered: {
                var c = clock.mapToItem(ls, clock.width / 2, clock.height / 2);
                var dx = c.x - lightHover.point.position.x, dy = c.y - lightHover.point.position.y;
                var l = Math.sqrt(dx * dx + dy * dy) || 1;
                ls.lightX = -dx / l; ls.lightY = Math.min(-0.25, -dy / l);
            }
        }

        function poke() {
            engaged = true;
            idleTimer.restart();
        }

        function submit() {
            if (busy || leaving || pass.length === 0) return;
            busy = true;
            message = "";
            if (!pam.start()) {
                busy = false;
                fail("Couldn't start authentication");
            }
        }

        function fail(msg) {
            pass = "";
            message = msg;
            fails++;
            msgTimer.restart();
        }

        function unlock() {
            if (leaving) return;
            leaving = true;
            closeTimer.start();
        }

        PamContext {
            id: pam
            configDirectory: "/etc/pam.d"
            config: "hyprlock"
            onPamMessage: {
                if (this.responseRequired) this.respond(ls.pass);
            }
            onCompleted: result => {
                ls.busy = false;
                if (result === PamResult.Success) ls.unlock();
                else ls.fail(result === PamResult.MaxTries ? "Too many attempts, try again shortly" : "Incorrect password");
            }
            onError: err => {
                ls.busy = false;
                ls.fail("Authentication error");
            }
        }

        Process {
            id: avatarProc
            running: true
            command: ["sh", "-c", "for f in \"$HOME/.face\" \"$HOME/.face.icon\" \"/var/lib/AccountsService/icons/$USER\"; do [ -f \"$f\" ] && { printf '%s' \"$f\"; exit 0; }; done"]
            stdout: StdioCollector {
                onStreamFinished: ls.avatarPath = text.trim()
            }
        }

        Process {
            id: capsProc
            command: ["sh", "-c", "hyprctl devices -j 2>/dev/null | jq -r '[.keyboards[] | select(.main) | .capsLock] | any'"]
            stdout: StdioCollector {
                onStreamFinished: ls.capsLock = text.trim() === "true"
            }
        }
        Timer { interval: 700; repeat: true; running: !ls.leaving; triggeredOnStart: true; onTriggered: if (!capsProc.running) capsProc.running = true }
        Timer { id: capsSoon; interval: 60; onTriggered: if (!capsProc.running) capsProc.running = true }

        Timer { id: showTimer; interval: 320; running: true; onTriggered: ls.shown = true }
        Timer { id: idleTimer; interval: 9000; onTriggered: if (ls.pass.length === 0 && !ls.busy) ls.engaged = false }
        Timer { id: msgTimer; interval: 3500; onTriggered: ls.message = "" }
        Timer { id: closeTimer; interval: 380; onTriggered: win.closeRequested() }
        Timer {
            id: failureHoldTimer
            interval: 5000  // Glance NotchOverlayController.failureHoldDuration = 5s
            onTriggered: {
                win.faceIdState = "idle";
                win.faceIdStateUpdated("idle");
            }
        }
        Timer {
            id: faceUnlockDelayTimer
            interval: 350
            onTriggered: {
                win.faceIdMode = false;
                // Keep faceIdState = "success" so unlockanimation.mp4 continues onto home screen!
                ls.unlock();
            }
        }
        Timer {
            id: fprintUnlockTimer
            interval: 350
            onTriggered: ls.unlock()
        }
        Timer {
            id: fprintRetryTimer
            interval: 1200
            onTriggered: {
                if (win.visible && win.fingerprintEnabled && !ls.leaving && ls.pass.length === 0) {
                    win.fprintState = "scanning";
                    fprintProc.running = false;
                    fprintProc.running = true;
                }
            }
        }

        Process {
            id: fprintProc
            running: false
            command: ["fprintd-verify"]
            stdout: SplitParser {
                onRead: function(line) {
                    if (line.indexOf("verify-match") !== -1) {
                        win.fprintState = "matched";
                        win.faceIdMode = false;
                        glanceBackend.stopScan();
                        fprintUnlockTimer.restart();
                    } else if (line.indexOf("verify-no-match") !== -1) {
                        win.fprintState = "nomatch";
                        fprintRetryTimer.restart();
                    }
                }
            }
        }

        // Glance-Linux Face ID backend IPC bridge (.venv/bin/python -m backend.daemon --stdio)
        Item {
            id: glanceBackend
            property bool isLowLight: false
            property string state: "idle"
            property bool pendingScan: false
            signal unlocked(string identityName)

            function startScan() {
                if (!daemonProc.running) {
                    pendingScan = true;
                    daemonProc.running = true;
                } else {
                    pendingScan = false;
                    daemonProc.write(JSON.stringify({ cmd: "startScan" }) + "\n");
                }
            }

            function stopScan() {
                pendingScan = false;
                if (daemonProc.running) {
                    daemonProc.write(JSON.stringify({ cmd: "stopScan" }) + "\n");
                }
                isLowLight = false;
                state = "idle";
                win.faceIdState = "idle";
                win.faceIdStateUpdated("idle");
            }

            onUnlocked: function(identityName) {
                fprintProc.running = false;
                win.fprintState = "idle";
                faceUnlockDelayTimer.restart();
            }

            Process {
                id: daemonProc
                running: true
                readonly property string repoDir: decodeURIComponent(String(Quickshell.shellDir).replace(/^file:\/\//, ""))
                workingDirectory: repoDir
                command: [repoDir + "/.venv/bin/python", "-m", "backend.daemon", "--stdio"]
                onStarted: {
                    if (glanceBackend.pendingScan) {
                        glanceBackend.pendingScan = false;
                        daemonProc.write(JSON.stringify({ cmd: "startScan" }) + "\n");
                    }
                }
                stdout: SplitParser {
                    onRead: function(line) {
                        try {
                            var msg = JSON.parse(line);
                            if (msg.event === "stateChanged") {
                                glanceBackend.state = msg.state || "idle";
                                win.faceIdState = glanceBackend.state;
                                win.faceIdStateUpdated(glanceBackend.state);
                                if (glanceBackend.state === "failed") failureHoldTimer.restart();
                                else failureHoldTimer.stop();
                            } else if (msg.event === "lowLightChanged") {
                                glanceBackend.isLowLight = !!msg.lowLight;
                            } else if (msg.event === "unlocked") {
                                glanceBackend.unlocked(msg.identity || "");
                            }
                        } catch (e) {}
                    }
                }
            }
        }

        function startBiometrics() {
            if (win.faceEnabled) {
                win.faceIdMode = true;
                glanceBackend.startScan();
            }
            if (win.fingerprintEnabled) {
                win.fprintState = "scanning";
                fprintProc.running = false;
                fprintProc.running = true;
            }
        }

        function stopBiometrics() {
            if (win.faceIdMode) {
                win.faceIdMode = false;
                glanceBackend.stopScan();
            }
            fprintRetryTimer.stop();
            fprintProc.running = false;
            win.fprintState = "idle";
        }

        Component.onCompleted: {
            if (win.hub) win.hub.widgetsWantWallpaper = true;
            ls.forceActiveFocus();
            if (win.visible) ls.startBiometrics();
        }

        Component.onDestruction: {
            fprintRetryTimer.stop();
            fprintProc.running = false;
            if (win.faceIdState !== "success") {
                glanceBackend.stopScan();
            }
        }

        Connections {
            target: win
            function onVisibleChanged() {
                if (win.visible) {
                    ls.startBiometrics();
                } else {
                    ls.stopBiometrics();
                }
            }
        }

        opacity: shown && !leaving ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: ls.leaving ? 380 : 620; easing.type: Easing.OutQuint } }

        Timer {
            interval: 1000
            running: !ls.leaving
            repeat: true
            onTriggered: ls.now = new Date()
        }

        Keys.onReleased: function(event) {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (!event.isAutoRepeat) ls.enterHeld = false;
            }
        }

        Keys.onPressed: function(event) {
            ls.poke();
            if (win.faceIdMode || win.fprintState === "scanning") {
                ls.stopBiometrics();
            }
            if (event.key === Qt.Key_CapsLock) capsSoon.restart();
            if (ls.busy || ls.leaving) { event.accepted = true; return; }
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                ls.enterHeld = true;
                if (event.isAutoRepeat) { event.accepted = true; return; }
                ls.submit();
            } else if (event.key === Qt.Key_Escape) {
                ls.pass = "";
                ls.message = "";
            } else if (event.key === Qt.Key_Backspace) {
                if (event.modifiers & Qt.ControlModifier) ls.pass = "";
                else ls.pass = ls.pass.slice(0, -1);
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_U) {
                ls.pass = "";
            } else if (event.text !== "" && event.text.charCodeAt(0) >= 32 && !(event.modifiers & Qt.ControlModifier)) {
                ls.pass += event.text;
                ls.message = "";
            }
            event.accepted = true;
        }

        // ═════════════ BACKDROP SCENE ═════════════
        Rectangle { anchors.fill: parent; color: "#0b0b10" }

        // Glance Edge Light (fades in when isLowLight is true, fades out on unlock)
        GlanceOverlay.EdgeLight {
            id: edgeLight
            z: 45
            active: glanceBackend.isLowLight && win.faceIdMode && !ls.leaving
        }

        Item {
            id: scene
            anchors.fill: parent

            Image {
                id: wall
                anchors.fill: parent
                source: ls.wallPath
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
                sourceSize.width: Math.max(1, Math.min(ls.width * 1.15, 2560))
                scale: ls.leaving ? 1.06 : (ls.shown ? 1.0 : 1.09)
                Behavior on scale { NumberAnimation { duration: ls.leaving ? 480 : 650; easing.type: Easing.OutQuint } }
                onStatusChanged: if (status === Image.Ready || status === Image.Error) ls.shown = true
            }

            // Soften wallpaper slightly when password field is engaged
            MultiEffect {
                source: wall
                anchors.fill: wall
                scale: wall.scale
                blurEnabled: true
                blurMax: 48
                blur: ls.engaged ? 0.45 : 0.0
                opacity: ls.engaged ? 1 : 0
                visible: opacity > 0.002
                Behavior on blur { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
            }

            // Blurred album art background when artMode is expanded (Apple Music style)
            Item {
                id: artBg
                anchors.fill: parent
                opacity: ls.clamp01(ls.artT)
                visible: opacity > 0.003
                Rectangle { anchors.fill: parent; color: "#0c0c10" }

                Repeater {
                    model: 2
                    delegate: MultiEffect {
                        required property int index
                        readonly property Item img: index === 0 ? ls.coverOld : ls.coverNew
                        anchors.fill: parent
                        scale: 1.25
                        source: img
                        autoPaddingEnabled: false
                        blurEnabled: true; blurMax: 64; blur: 1.0
                        saturation: 0.25
                        brightness: -0.16
                        opacity: index === 1 ? ls.bgProg : (ls.bgProg < 1 ? 1 : 0)
                        visible: img.status === Image.Ready && opacity > 0.003
                        z: index
                    }
                }
            }

            // Top/bottom vignette so white text always reads cleanly
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.22) }
                    GradientStop { position: 0.35; color: Qt.rgba(0, 0, 0, 0.0) }
                    GradientStop { position: 0.72; color: Qt.rgba(0, 0, 0, 0.0) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.30) }
                }
            }
        }

        // Shared, pre-blurred copy of the scene that every glass slab AND the clock refract
        ShaderEffectSource {
            id: sceneTex
            sourceItem: scene
            live: true
            visible: false
            textureSize: Qt.size(Math.max(1, Math.round(ls.width / 2)), Math.max(1, Math.round(ls.height / 2)))
        }
        MultiEffect {
            id: sceneBlurFx
            source: sceneTex
            width: sceneTex.textureSize.width
            height: sceneTex.textureSize.height
            blurEnabled: true
            blurMax: 32
            blur: 0.35
            autoPaddingEnabled: false
            visible: false
        }
        ShaderEffectSource {
            id: glassTex
            sourceItem: sceneBlurFx
            live: true
            mipmap: true
            visible: false
        }

        MouseArea {
            anchors.fill: parent
            z: -1
            hoverEnabled: true
            property point last: Qt.point(-1, -1)
            onPositionChanged: mouse => {
                if (last.x >= 0 && (Math.abs(mouse.x - last.x) > 2 || Math.abs(mouse.y - last.y) > 2)) ls.poke();
                last = Qt.point(mouse.x, mouse.y);
            }
            onClicked: { ls.forceActiveFocus(); ls.poke(); }
        }

        // ═════════════ STATUS (top right) ═════════════
        Row {
            anchors.top: parent.top; anchors.right: parent.right
            anchors.topMargin: 16 * ls.u; anchors.rightMargin: 24 * ls.u
            spacing: 7 * ls.u
            visible: UPower.displayDevice !== null
            opacity: ls.shown && !ls.leaving ? 0.95 : 0
            Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }

            readonly property real pct: {
                var d = UPower.displayDevice;
                if (!d) return 0;
                return Math.round(d.percentage <= 1.0 ? d.percentage * 100 : d.percentage);
            }
            readonly property bool charging: UPower.displayDevice
                && (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.pct + "%"
                color: "white"; font.family: ls.fam; font.pixelSize: 13 * ls.u; font.weight: Font.Medium
            }
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 27 * ls.u; height: 13 * ls.u
                Rectangle {
                    id: batBody
                    width: parent.width - 3 * ls.u; height: parent.height
                    radius: 4 * ls.u
                    color: "transparent"
                    border.width: 1.2; border.color: Qt.rgba(1, 1, 1, 0.55)
                    Rectangle {
                        x: 2 * ls.u; y: 2 * ls.u
                        height: parent.height - 4 * ls.u
                        width: Math.max(2, (parent.width - 4 * ls.u) * parent.parent.parent.pct / 100)
                        radius: 2 * ls.u
                        color: parent.parent.parent.charging ? "#34c759" : (parent.parent.parent.pct <= 20 ? "#ff453a" : "white")
                    }
                }
                Rectangle {
                    x: batBody.width + 1 * ls.u; anchors.verticalCenter: batBody.verticalCenter
                    width: 1.6 * ls.u; height: 4.5 * ls.u; radius: 1
                    color: Qt.rgba(1, 1, 1, 0.55)
                }
            }
        }

        // ═════════════ LIQUID GLASS CLOCK (exact MacShell MacLock) ═════════════
        Item {
            id: clock
            x: (ls.width - width) / 2
            y: 0.075 * ls.height
            width: Math.max(dateTxt.implicitWidth, timeItem.width)
            height: dateTxt.implicitHeight + timeItem.y - dateTxt.height + timeItem.height
            transform: [
                Translate {
                    y: -ls.pressTop * 0.45
                    Behavior on y { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
                },
                Scale {
                    origin.x: clock.width / 2; origin.y: 0
                    xScale: 1 + 0.06 * ls.squishK(ls.pressTop)
                    yScale: 1 - 0.14 * ls.squishK(ls.pressTop)
                    Behavior on xScale { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
                    Behavior on yScale { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
                }
            ]

            MorphText {
                id: dateTxt
                horizontalAlignment: Text.AlignHCenter
                renderType: Text.NativeRendering
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(ls.now, "dddd, MMMM d")
                color: Qt.rgba(1, 1, 1, 0.92)
                font.family: ls.fam
                font.pixelSize: 25 * ls.u; font.weight: Font.DemiBold
                layer.enabled: true
                layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.6; shadowOpacity: 0.25; shadowVerticalOffset: 1 }
            }

            Item {
                id: timeItem
                anchors.top: dateTxt.bottom
                anchors.topMargin: -14 * ls.u
                anchors.horizontalCenter: parent.horizontalCenter
                width: timeTxt.implicitWidth + 40
                height: timeTxt.implicitHeight
                readonly property real mp: Math.max(48 * ls.u, ls.clockPx * 0.5)

                MorphText {
                    id: timeTxt
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    duration: 560
                    useBlur: false
                    animateWidth: false
                    stretch: false
                    scaleIn: 1.03; scaleOut: 0.97
                    text: ((ls.now.getHours() % 12) || 12) + Qt.formatTime(ls.now, ":mm")
                    color: "white"
                    font.family: ls.ckFamily; font.pixelSize: ls.clockPx; font.weight: Font.Bold
                    font.variableAxes: ({ "wght": ls.clockWght })
                    font.letterSpacing: -1.5 * ls.u
                    renderType: Text.QtRendering
                    visible: false
                }

                ShaderEffectSource {
                    id: timeMaskRaw
                    sourceItem: timeTxt; hideSource: true; visible: false; smooth: true
                    sourceRect: Qt.rect(-timeItem.mp, -timeItem.mp, timeTxt.width + 2 * timeItem.mp, timeTxt.height + 2 * timeItem.mp)
                }

                MultiEffect {
                    id: timeMaskFx
                    width: timeMaskRaw.sourceRect.width; height: timeMaskRaw.sourceRect.height
                    source: timeMaskRaw
                    blurEnabled: true; blurMax: 48; blur: timeTxt.morphBlur
                    autoPaddingEnabled: false
                    visible: false
                }

                ShaderEffectSource { id: timeMask; sourceItem: timeMaskFx; visible: false; smooth: true }

                MultiEffect {
                    id: timeHeightFx
                    width: timeMaskFx.width; height: timeMaskFx.height
                    source: timeMask
                    blurEnabled: true; blurMax: 16
                    blur: Math.max(0.12, Math.min(0.6, ls.clockPx * 0.04 / 16))
                    autoPaddingEnabled: false
                    visible: false
                }

                ShaderEffectSource { id: timeHeight; sourceItem: timeHeightFx; visible: false; smooth: true }

                MultiEffect {
                    x: timeTxt.x - timeItem.mp; y: timeTxt.y - timeItem.mp + 8 * ls.u
                    width: timeMaskFx.width; height: timeMaskFx.height
                    source: timeMask
                    blurEnabled: true; blurMax: 64; blur: 1.0
                    colorization: 1.0; colorizationColor: "black"; brightness: -1.0
                    opacity: 0.22
                }

                ShaderEffect {
                    id: timeGlass
                    x: timeTxt.x - timeItem.mp; y: timeTxt.y - timeItem.mp
                    width: timeMaskFx.width; height: timeMaskFx.height
                    fragmentShader: Qt.resolvedUrl("glasstext.frag.qsb")
                    readonly property point fp: { ls.clockPx; clock.y; clock.x; timeItem.x; timeTxt.x; timeTxt.width; return timeGlass.mapToItem(ls, 0, 0); }
                    property variant src: glassTex
                    property variant mask: timeMask
                    property variant hmap: timeHeight
                    property vector2d itemSize: Qt.vector2d(width, height)
                    property vector2d srcSize: Qt.vector2d(ls.width, ls.height)
                    property vector2d srcOffset: Qt.vector2d(fp.x, fp.y)
                    property real mode: 1
                    property real intensity: ls.ckIntensity
                    property real refract: (6 + 4 * (1 - ls.ckIntensity)) * ls.u
                    property real bevel: 4.5
                    property color tint: ls.ckTint
                    property vector2d lightDir: Qt.vector2d(ls.lightX, ls.lightY)
                    onStatusChanged: if (status === ShaderEffect.Error) console.log("[maclock] clock shader:", log)
                }

                Text {
                    visible: timeGlass.status === ShaderEffect.Error
                    anchors.fill: timeTxt
                    text: timeTxt.text; font: timeTxt.font
                    horizontalAlignment: Text.AlignHCenter
                    color: Qt.rgba(1, 1, 1, 0.85)
                }
            }
        }

        // ═════════════ COVER HAND-OVER (burn.frag) ═════════════
        readonly property string coverUrl: media.pl && media.pl.trackArtUrl ? media.pl.trackArtUrl : ""
        property int coverIdx: 0
        property real coverProg: 1
        property real coverSeed: 0
        property bool coverPending: false
        onCoverUrlChanged: {
            if (coverUrl === "") return;
            var cur = coverIdx === 0 ? coverA : coverB;
            if (cur.source.toString() === coverUrl) return;
            if (cur.source.toString() === "") { cur.source = coverUrl; return; }
            (coverIdx === 0 ? coverB : coverA).source = coverUrl;
            coverPending = true;
            coverWait.restart();
            coverTry();
        }
        function coverTry() {
            if (!coverPending) return;
            var t = coverIdx === 0 ? coverB : coverA;
            if (t.status === Image.Loading && coverWait.running) return;
            coverPending = false;
            coverWait.stop();
            coverIdx = 1 - coverIdx;
            coverSeed = Math.random();
            coverAnim.restart();
            bgAnim.restart();
        }
        Timer { id: coverWait; interval: 1500; onTriggered: ls.coverTry() }
        NumberAnimation { id: coverAnim; target: ls; property: "coverProg"; from: 0; to: 1; duration: 1100; easing.type: Easing.InOutCubic }
        property real bgProg: 1
        NumberAnimation { id: bgAnim; target: ls; property: "bgProg"; from: 0; to: 1; duration: 650; easing.type: Easing.OutCubic }
        Image { id: coverA; visible: false; width: 600; height: 600; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; sourceSize: Qt.size(600, 600); onStatusChanged: ls.coverTry() }
        Image { id: coverB; visible: false; width: 600; height: 600; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; sourceSize: Qt.size(600, 600); onStatusChanged: ls.coverTry() }
        readonly property Item coverNew: coverIdx === 0 ? coverA : coverB
        readonly property Item coverOld: coverIdx === 0 ? coverB : coverA

        // ═════════════ NOW PLAYING (exact MacShell MacLock) ═════════════
        Item {
            id: media
            visible: opacity > 0.002
            readonly property bool expanded: ls.artMode
            readonly property real bigArt: width
            width: 372 * ls.u
            height: (150 * ls.u) + ((138 * ls.u) - (150 * ls.u)) * ls.artT
            x: (ls.width - width) / 2
            readonly property bool on: ls.shown && !ls.leaving && ls.hasMedia
            onOnChanged: if (!on) ls.artMode = false

            readonly property real slotTop: 0.075 * ls.height + clock.height + 22 * ls.u + ls.panelRoom
            readonly property real slotBottom: ls.height - login.height - 96 * ls.u - height
            readonly property real base: ls.mediaSlot === "bottom" ? slotBottom : slotTop
            property real dragOff: 0
            property bool settling: false
            readonly property bool dragging: mediaDrag.active
            y: base + dragOff
            property bool settled: false
            Timer { running: ls.shown; interval: 900; onTriggered: media.settled = true }
            opacity: on ? 1 : 0
            scale: !on ? 0.94 : (dragging ? 1.04 : 1)

            transform: Scale {
                origin.x: media.width / 2; origin.y: ls.pressTop > 0 ? 0 : media.height
                xScale: 1 + 0.05 * ls.squishK(Math.max(ls.pressTop, ls.pressBottom))
                yScale: 1 - 0.10 * ls.squishK(Math.max(ls.pressTop, ls.pressBottom))
                Behavior on xScale { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
                Behavior on yScale { enabled: !media.dragging; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
            }
            z: dragging ? 10 : 0
            Behavior on y { enabled: media.settled && !media.dragging && !media.settling && !ls.npAnimating; NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }

            DragHandler {
                id: mediaDrag
                target: null
                xAxis.enabled: false
                cursorShape: Qt.ClosedHandCursor
                onTranslationChanged: {
                    if (!active) return;
                    var lo = media.slotTop - media.base, hi = media.slotBottom - media.base, t = translation.y;
                    if (t < lo) t = lo - Math.sqrt(lo - t) * 7;
                    else if (t > hi) t = hi + Math.sqrt(t - hi) * 7;
                    media.dragOff = t;
                }
                onActiveChanged: {
                    ls.poke();
                    if (active) { settleAnim.stop(); return; }
                    var cur = media.base + media.dragOff;
                    var slot = Math.abs(cur - media.slotBottom) < Math.abs(cur - media.slotTop) ? "bottom" : "top";
                    media.settling = true;
                    var newBase = slot === "bottom" ? media.slotBottom : media.slotTop;
                    media.dragOff = cur - newBase;
                    ls.mediaSlot = slot;
                    settleAnim.restart();
                }
            }
            NumberAnimation {
                id: settleAnim
                target: media; property: "dragOff"; to: 0
                duration: 650; easing.type: Easing.OutQuint
                onFinished: media.settling = false
            }
            Behavior on opacity { NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }
            Behavior on scale { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }

            property var pl: null
            Connections { target: ls; function onPlayerChanged() { if (ls.player) media.pl = ls.player; } }
            Component.onCompleted: pl = ls.player

            Glass {
                anchors.fill: parent
                src: glassTex; frame: ls
                cornerR: 28 * ls.u; thickness: 26; tint: 0.48; shadowAmt: 0.55
            }
            HoverHandler { id: mediaHover }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6 * ls.u
                width: 34 * ls.u; height: 4 * ls.u; radius: height / 2
                color: "white"
                opacity: media.dragging ? 0.7 : (mediaHover.hovered ? 0.35 : 0)
                Behavior on opacity { NumberAnimation { duration: 220 } }
            }

            // Cover Art (tap to enlarge into full-width artwork mode)
            Item {
                id: art
                parent: ls
                z: media.z + 1
                visible: media.visible
                opacity: media.opacity
                readonly property real r: (11 * ls.u) + ((28 * ls.u) - (11 * ls.u)) * ls.artT
                x: (media.x + 16 * ls.u) + ((media.x) - (media.x + 16 * ls.u)) * ls.artT
                y: (media.y + 16 * ls.u) + ((media.y - media.bigArt - 24 * ls.u) - (media.y + 16 * ls.u)) * ls.artT
                width: (58 * ls.u) + ((media.bigArt) - (58 * ls.u)) * ls.artT
                height: width
                RectangularShadow {
                    anchors.fill: parent
                    radius: art.r
                    blur: 40 * ls.u; spread: 0
                    offset.y: 14 * ls.u
                    color: Qt.rgba(0, 0, 0, 0.55)
                    opacity: Math.max(0, Math.min(1, ls.artT))
                }
                Rectangle { anchors.fill: parent; radius: art.r; color: Qt.rgba(1, 1, 1, 0.12) }
                TapHandler { onTapped: { ls.artMode = !ls.artMode; ls.poke(); } }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Glyph {
                    visible: artImg.status !== Image.Ready
                    anchors.centerIn: parent; width: 24 * ls.u; height: 24 * ls.u
                    kind: "note"; color: Qt.rgba(1, 1, 1, 0.6)
                }
                ShaderEffectSource { id: covOldSrc; sourceItem: ls.coverOld; visible: false; smooth: true; mipmap: true }
                ShaderEffectSource { id: covNewSrc; sourceItem: ls.coverNew; visible: false; smooth: true; mipmap: true }
                ShaderEffect {
                    id: artImg
                    anchors.fill: parent
                    readonly property int status: ls.coverNew.status
                    visible: ls.coverUrl !== ""
                    opacity: ls.coverNew.status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
                    fragmentShader: Qt.resolvedUrl("burn.frag.qsb")
                    property variant oldTex: covOldSrc
                    property variant newTex: covNewSrc
                    property real progress: ls.coverProg
                    property vector2d itemSize: Qt.vector2d(width, height)
                    property real radius: art.r
                    property real seed: ls.coverSeed
                }
                Rectangle {
                    anchors.fill: parent; radius: art.r; color: "transparent"
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
                }
            }

            Column {
                id: txtCol
                x: (87 * ls.u) + ((18 * ls.u) - (87 * ls.u)) * ls.artT
                y: (16 * ls.u + (58 * ls.u - height) / 2) + ((16 * ls.u) - (16 * ls.u + (58 * ls.u - height) / 2)) * ls.artT
                width: media.width - x - 18 * ls.u
                spacing: 2 * ls.u
                MorphText {
                    width: parent.width; elide: Text.ElideRight
                    text: media.pl ? (media.pl.trackTitle || "") : ""
                    horizontalAlignment: media.expanded ? Text.AlignHCenter : Text.AlignLeft
                    color: "white"; font.family: ls.fam; font.pixelSize: 15 * ls.u; font.weight: Font.DemiBold; animateWidth: false
                }
                MorphText {
                    width: parent.width; elide: Text.ElideRight
                    text: media.pl ? (media.pl.trackArtist || media.pl.identity || "") : ""
                    horizontalAlignment: media.expanded ? Text.AlignHCenter : Text.AlignLeft
                    color: Qt.rgba(1, 1, 1, 0.66); font.family: ls.fam; font.pixelSize: 13 * ls.u; animateWidth: false
                }
            }

            // Scrubber
            Item {
                id: scrub
                x: 18 * ls.u; width: parent.width - 36 * ls.u
                y: (88 * ls.u) + ((txtCol.y + txtCol.height + 10 * ls.u) - (88 * ls.u)) * ls.artT
                height: 16 * ls.u
                readonly property real len: media.pl && media.pl.lengthSupported ? media.pl.length : 0
                property real pos: 0
                readonly property real frac: len > 0 ? Math.max(0, Math.min(1, pos / len)) : 0
                function fmt(s) { s = Math.max(0, Math.floor(s)); var m = Math.floor(s / 60), r = s % 60; return m + ":" + (r < 10 ? "0" : "") + r; }
                Timer {
                    interval: 500; repeat: true; triggeredOnStart: true
                    running: media.visible && media.pl !== null
                    onTriggered: {
                        if (!media.pl) return;
                        if (media.pl.positionSupported) {
                            media.pl.positionChanged();
                            scrub.pos = media.pl.position;
                        }
                    }
                }
                Text {
                    id: tL
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    text: scrub.fmt(scrub.pos)
                    color: Qt.rgba(1, 1, 1, 0.6); font.family: ls.fam; font.pixelSize: 11 * ls.u; font.features: ({ "tnum": 1 })
                }
                Text {
                    id: tR
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    text: scrub.len > 0 ? "-" + scrub.fmt(scrub.len - scrub.pos) : "--:--"
                    color: Qt.rgba(1, 1, 1, 0.6); font.family: ls.fam; font.pixelSize: 11 * ls.u; font.features: ({ "tnum": 1 })
                }
                Item {
                    id: bar
                    anchors.left: tL.right; anchors.right: tR.left
                    anchors.leftMargin: 10 * ls.u; anchors.rightMargin: 10 * ls.u
                    anchors.verticalCenter: parent.verticalCenter
                    height: (barMa.containsMouse || barMa.pressed ? 8 : 5) * ls.u
                    Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                    Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.22) }
                    Rectangle {
                        height: parent.height; radius: height / 2
                        width: Math.max(height, parent.width * scrub.frac)
                        color: Qt.rgba(1, 1, 1, 0.88)
                        Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.Linear } }
                    }
                    MouseArea {
                        id: barMa
                        anchors.fill: parent; anchors.margins: -8
                        hoverEnabled: true
                        enabled: media.pl !== null && media.pl.canSeek && scrub.len > 0
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: mouse => {
                            var f = Math.max(0, Math.min(1, (mouse.x - 8) / bar.width));
                            media.pl.position = f * scrub.len;
                            scrub.pos = f * scrub.len;
                        }
                    }
                }
            }

            // Transport Controls (MorphGlyph + glass hover halo)
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: scrub.y + scrub.height + 6 * ls.u
                spacing: 26 * ls.u
                Repeater {
                    model: ["prev", "play", "next"]
                    delegate: Item {
                        id: tb
                        required property string modelData
                        readonly property bool big: modelData === "play"
                        width: (big ? 38 : 32) * ls.u; height: 34 * ls.u
                        readonly property bool can: media.pl !== null && (modelData === "prev" ? media.pl.canGoPrevious
                                                    : modelData === "next" ? media.pl.canGoNext : media.pl.canTogglePlaying)
                        opacity: can ? 1 : 0.35
                        Rectangle {
                            anchors.centerIn: parent
                            width: 40 * ls.u; height: width; radius: width / 2
                            color: Qt.rgba(1, 1, 1, tma.pressed ? 0.20 : 0.12)
                            opacity: tma.containsMouse ? 1 : 0
                            scale: tma.containsMouse ? 1 : 0.6
                            Behavior on opacity { NumberAnimation { duration: 180 } }
                            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                        }
                        MorphGlyph {
                            anchors.centerIn: parent
                            width: (tb.big ? 26 : 22) * ls.u; height: width
                            kind: tb.modelData === "play" ? (media.pl && media.pl.isPlaying ? "pause" : "play") : tb.modelData
                            color: "white"
                            scale: tma.pressed ? 0.84 : 1
                            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                        }
                        MouseArea {
                            id: tma
                            anchors.fill: parent; anchors.margins: -4
                            hoverEnabled: true
                            enabled: tb.can
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (tb.modelData === "prev") media.pl.previous();
                                else if (tb.modelData === "next") media.pl.next();
                                else media.pl.togglePlaying();
                            }
                        }
                    }
                }
            }
        }

        // ═════════════ LOGIN (avatar + username + Liquid Glass PAM password pill) ═════════════
        Column {
            id: login
            anchors.horizontalCenter: parent.horizontalCenter
            y: ls.height - height - (ls.shown && !ls.leaving ? 48 : 30) * ls.u
            opacity: ls.shown && !ls.leaving ? 1 : 0
            spacing: 10 * ls.u
            Behavior on y { NumberAnimation { duration: ls.leaving ? 380 : 650; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: ls.leaving ? 260 : 650; easing.type: Easing.OutQuint } }

            // User Avatar
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 68 * ls.u; height: width
                scale: ls.engaged ? 1.0 : 0.94
                Behavior on scale { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }

                Rectangle {
                    anchors.fill: parent; radius: width / 2
                    color: Qt.rgba(1, 1, 1, 0.16)
                    Text {
                        anchors.centerIn: parent
                        visible: avatarImg.status !== Image.Ready
                        text: (ls.userName || "?").charAt(0).toUpperCase()
                        color: "white"; font.family: ls.fam; font.pixelSize: 28 * ls.u; font.weight: Font.DemiBold
                    }
                }
                Item {
                    id: avMask
                    anchors.fill: parent; visible: false
                    layer.enabled: true; layer.smooth: true
                    Rectangle { anchors.fill: parent; radius: width / 2; color: "black" }
                }
                Image {
                    id: avatarImg
                    anchors.fill: parent
                    source: ls.avatarPath !== "" ? "file://" + ls.avatarPath : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true; smooth: true; mipmap: true
                    sourceSize: Qt.size(256, 256)
                    layer.enabled: true; layer.smooth: true
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: avMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                }
                Rectangle {
                    anchors.fill: parent; radius: width / 2; color: "transparent"
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22)
                }
            }

            // Username
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ls.userName
                color: "white"; font.family: ls.fam; font.pixelSize: 15 * ls.u; font.weight: Font.DemiBold
                layer.enabled: true
                layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.5; shadowOpacity: 0.3; shadowVerticalOffset: 1 }
            }

            // Password Pill
            Item {
                id: pwBox
                anchors.horizontalCenter: parent.horizontalCenter
                width: (ls.pass.length > 0 || ls.engaged ? 236 : 210) * ls.u
                height: 36 * ls.u
                Behavior on width { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }
                readonly property bool pressed: pwMa.pressed || ls.enterHeld
                transform: [
                    Translate { id: shakeT; x: 0 },
                    Scale {
                        origin.x: pwBox.width / 2; origin.y: pwBox.height / 2
                        xScale: pwBox.pressed ? 1.045 : 1.0
                        yScale: pwBox.pressed ? 0.86 : 1.0
                        Behavior on xScale { NumberAnimation { duration: pwBox.pressed ? 140 : 420; easing.type: Easing.OutQuint } }
                        Behavior on yScale { NumberAnimation { duration: pwBox.pressed ? 140 : 420; easing.type: Easing.OutQuint } }
                    }
                ]

                SequentialAnimation {
                    id: shake
                    NumberAnimation { target: shakeT; property: "x"; to: -16 * ls.u; duration: 55; easing.type: Easing.OutQuint }
                    NumberAnimation { target: shakeT; property: "x"; to: 14 * ls.u; duration: 80; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeT; property: "x"; to: -10 * ls.u; duration: 75; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeT; property: "x"; to: 7 * ls.u; duration: 70; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeT; property: "x"; to: -3 * ls.u; duration: 65; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 90; easing.type: Easing.OutQuint }
                }
                Connections { target: ls; function onFailsChanged() { if (ls.fails > 0) shake.restart(); } }

                Glass {
                    anchors.fill: parent
                    src: glassTex; frame: ls
                    cornerR: height / 2; thickness: 18; tint: 0.50; shadowAmt: 0.4
                }

                MouseArea {
                    id: pwMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.IBeamCursor
                    onPressed: { ls.forceActiveFocus(); ls.poke(); }
                }

                ContourGlow {
                    cornerR: pwBox.height / 2
                    hovered: pwMa.containsMouse || pwBox.pressed
                    boost: pwBox.pressed ? 1.6 : 1.0
                    at: pwMa.containsMouse ? Qt.point(pwMa.mouseX, pwMa.mouseY) : Qt.point(pwBox.width / 2, 0)
                    glowColor: "white"
                }

                Text {
                    anchors.left: parent.left; anchors.leftMargin: 16 * ls.u
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Enter Password"
                    color: Qt.rgba(1, 1, 1, 0.62)
                    font.family: ls.fam; font.pixelSize: 14 * ls.u
                    opacity: ls.pass.length === 0 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                }

                ListModel { id: dotModel }
                function syncDots() {
                    var want = ls.pass.length, alive = 0, i;
                    for (i = 0; i < dotModel.count; i++) if (!dotModel.get(i).dying) alive++;
                    while (alive < want) { dotModel.append({ dying: false }); alive++; }
                    for (i = dotModel.count - 1; i >= 0 && alive > want; i--)
                        if (!dotModel.get(i).dying) { dotModel.setProperty(i, "dying", true); alive--; }
                }
                Connections { target: ls; function onPassChanged() { pwBox.syncDots(); } }

                Item {
                    anchors.left: parent.left; anchors.leftMargin: 16 * ls.u
                    anchors.right: ls.capsLock ? capsIcon.left : goBtn.left; anchors.rightMargin: 8 * ls.u
                    anchors.verticalCenter: parent.verticalCenter
                    height: 12 * ls.u
                    clip: true
                    Row {
                        id: dotRow
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.min(0, parent.width - width)
                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Repeater {
                            model: dotModel
                            delegate: Item {
                                id: dotCell
                                required property int index
                                required property bool dying
                                readonly property real step: 12 * ls.u
                                property real grow: 0
                                width: step * grow; height: 12 * ls.u
                                Component.onCompleted: grow = 1
                                onDyingChanged: if (dying) { grow = 0; dotGone.start(); }
                                Behavior on grow { NumberAnimation { duration: dotCell.dying ? 200 : 240; easing.type: Easing.OutCubic } }
                                Rectangle {
                                    x: 2.5 * ls.u; anchors.verticalCenter: parent.verticalCenter
                                    width: 7 * ls.u; height: width; radius: width / 2
                                    color: "white"
                                    opacity: dotCell.grow
                                    scale: 0.35 + 0.65 * dotCell.grow
                                }
                                Timer { id: dotGone; interval: 230; onTriggered: { for (var i = dotModel.count - 1; i >= 0; i--) if (dotModel.get(i).dying) { dotModel.remove(i); break; } } }
                            }
                        }
                    }
                }

                // Caps Lock Indicator
                Item {
                    id: capsIcon
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: goBtn.on ? goBtn.left : parent.right
                    anchors.rightMargin: goBtn.on ? 6 * ls.u : 12 * ls.u
                    width: 18 * ls.u; height: width
                    opacity: ls.capsLock ? 0.9 : 0
                    scale: ls.capsLock ? 1 : 0.5
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                    Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                    Canvas {
                        anchors.fill: parent
                        onWidthChanged: requestPaint()
                        onPaint: {
                            var c = getContext("2d"); c.reset();
                            var s = width / 18;
                            c.scale(s, s);
                            c.strokeStyle = "white"; c.fillStyle = "white";
                            c.lineWidth = 1.5; c.lineJoin = "round"; c.lineCap = "round";
                            c.beginPath();
                            c.moveTo(9, 2.2); c.lineTo(15.6, 9.2); c.lineTo(12, 9.2); c.lineTo(12, 12.4);
                            c.lineTo(6, 12.4); c.lineTo(6, 9.2); c.lineTo(2.4, 9.2); c.closePath();
                            c.stroke();
                            c.beginPath(); c.moveTo(6, 15.4); c.lineTo(12, 15.4); c.stroke();
                        }
                    }
                }

                // Submit Arrow / PAM Spinner
                Item {
                    id: goBtn
                    anchors.right: parent.right; anchors.rightMargin: 6 * ls.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24 * ls.u; height: width
                    readonly property bool on: ls.pass.length > 0 || ls.busy
                    opacity: on ? 1 : 0
                    scale: on ? 1 : 0.4
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutQuint } }
                    Rectangle {
                        anchors.fill: parent; radius: width / 2
                        color: Qt.rgba(1, 1, 1, goMa.pressed ? 0.42 : 0.26)
                        visible: !ls.busy
                    }
                    Canvas {
                        anchors.fill: parent
                        visible: !ls.busy
                        onPaint: {
                            var c = getContext("2d"); c.reset();
                            var w = width;
                            c.strokeStyle = "white"; c.lineWidth = Math.max(1.6, w * 0.085); c.lineCap = "round"; c.lineJoin = "round";
                            c.beginPath(); c.moveTo(w * 0.28, w * 0.5); c.lineTo(w * 0.72, w * 0.5); c.stroke();
                            c.beginPath(); c.moveTo(w * 0.53, w * 0.31); c.lineTo(w * 0.72, w * 0.5); c.lineTo(w * 0.53, w * 0.69); c.stroke();
                        }
                        onWidthChanged: requestPaint()
                    }
                    Canvas {
                        anchors.fill: parent
                        visible: ls.busy
                        onPaint: {
                            var c = getContext("2d"); c.reset();
                            var w = width;
                            c.strokeStyle = "white"; c.lineWidth = Math.max(1.6, w * 0.09); c.lineCap = "round";
                            c.beginPath(); c.arc(w / 2, w / 2, w * 0.36, 0, Math.PI * 1.4); c.stroke();
                        }
                        onWidthChanged: requestPaint()
                        RotationAnimator on rotation { from: 0; to: 360; duration: 800; loops: Animation.Infinite; running: ls.busy }
                    }
                    MouseArea {
                        id: goMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ls.submit()
                    }
                }
            }

            // Hint / Error Line
            MorphText {
                horizontalAlignment: Text.AlignHCenter
                anchors.horizontalCenter: parent.horizontalCenter
                text: ls.message !== "" ? ls.message : (win.fingerprintEnabled ? "Touch ID or Enter Password" : "Enter your password to unlock")
                color: ls.message !== "" ? Qt.rgba(1, 0.78, 0.76, 0.95) : Qt.rgba(1, 1, 1, 0.55)
                font.family: ls.fam; font.pixelSize: 12 * ls.u
                opacity: (ls.engaged || ls.message !== "" || win.fingerprintEnabled) ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 300 } }
            }

            // Touch ID / Fingerprint Scan Animation (visible when Fingerprint Unlock is enabled)
            Item {
                id: touchIdBadge
                anchors.horizontalCenter: parent.horizontalCenter
                width: 48 * ls.u
                height: 48 * ls.u
                visible: win.fingerprintEnabled && win.fprintState !== "idle" && !ls.leaving

                property real shakeX: 0
                transform: Translate { x: touchIdBadge.shakeX }

                Connections {
                    target: win
                    function onFprintStateChanged() {
                        if (win.fprintState === "nomatch") fpShake.restart();
                    }
                }
                SequentialAnimation {
                    id: fpShake
                    NumberAnimation { target: touchIdBadge; property: "shakeX"; to: 8; duration: 55 }
                    NumberAnimation { target: touchIdBadge; property: "shakeX"; to: -8; duration: 60 }
                    NumberAnimation { target: touchIdBadge; property: "shakeX"; to: 5; duration: 55 }
                    NumberAnimation { target: touchIdBadge; property: "shakeX"; to: 0; duration: 70 }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: win.fprintState === "matched" ? Qt.rgba(0.188, 0.82, 0.345, 0.16)
                         : win.fprintState === "nomatch" ? Qt.rgba(1.0, 0.27, 0.23, 0.16)
                         : Qt.rgba(0, 0, 0, 0.28)
                    border.width: 1
                    border.color: win.fprintState === "matched" ? Qt.rgba(0.188, 0.82, 0.345, 0.55)
                                : win.fprintState === "nomatch" ? Qt.rgba(1.0, 0.27, 0.23, 0.55)
                                : Qt.rgba(1, 1, 1, 0.16)
                    scale: win.fprintState === "matched" ? 1.12 : 1.0
                    Behavior on scale { SpringAnimation { spring: 4.5; damping: 0.45 } }

                    TouchIdGlyph {
                        anchors.centerIn: parent
                        width: parent.width * 0.68
                        height: parent.height * 0.68
                        state: win.fprintState
                    }
                }
            }
        }
    }
}
