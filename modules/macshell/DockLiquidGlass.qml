import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// Real-time Apple Liquid Glass shader layer for Atoll Dock (ported from 0-ss/MacShell dockglass.frag).
Item {
    id: root

    property var hub: null
    property var screen: null
    property bool active: true
    property real cornerRadius: 24
    property bool darkMode: true
    property real glassOpacity: 0.30
    property real liquidStrength: 1.0
    property real blurRadius: 20.0
    property color edgeColor: "#8A9AB5"

    readonly property url shaderUrl: Qt.resolvedUrl("dockglass.frag.qsb")

    Binding {
        target: root.hub
        property: "dockWantsGeo"
        value: root.active && root.visible && (root.hub ? root.hub.liquidGlassEnabled : true)
        when: root.hub !== null
    }
    Binding {
        target: root.hub
        property: "dockWantsWallpaper"
        value: root.active && root.visible && (root.hub ? root.hub.liquidGlassEnabled : true)
        when: root.hub !== null
    }

    function wallpaperFor(screenName) {
        if (!hub || !hub.wallpaperMap) return "";
        var wm = hub.wallpaperMap;
        return wm["wallpaper.monitors." + screenName] || wm["wallpaper.last"] || wm["wallpaper.default"] || "";
    }

    // Offscreen backdrop: wallpaper + live Hyprland windows on this monitor
    // Keep glassBackdrop alive (never tear down ScreencopyViews mid-frame on unhover)
    Loader {
        id: glassBackdrop
        active: root.hub !== null && root.screen !== null && root.hub.liquidGlassEnabled
        sourceComponent: Item {
            id: flatRoot
            width: root.screen ? root.screen.width : 1920
            height: root.screen ? root.screen.height : 1080

            readonly property string wpPath: root.wallpaperFor(root.screen ? root.screen.name : "")

            Rectangle { x: -160; y: -160; width: parent.width + 320; height: parent.height + 320; color: "#000000" }

            ShaderEffectSource {
                id: flatSrc
                anchors.fill: parent
                sourceItem: bd
                live: root.active && root.visible
                hideSource: false
            }
            // Mirror screen edges outward 160px so refraction/blur near bottom edge never samples black
            ShaderEffectSource { x: flatRoot.width; y: 0; width: 160; height: flatRoot.height; sourceItem: flatSrc; sourceRect: Qt.rect(flatRoot.width - 160, 0, 160, flatRoot.height); textureMirroring: ShaderEffectSource.MirrorHorizontally; live: root.active && root.visible; hideSource: false }
            ShaderEffectSource { x: -160; y: 0; width: 160; height: flatRoot.height; sourceItem: flatSrc; sourceRect: Qt.rect(0, 0, 160, flatRoot.height); textureMirroring: ShaderEffectSource.MirrorHorizontally; live: root.active && root.visible; hideSource: false }
            ShaderEffectSource { x: 0; y: -160; width: flatRoot.width; height: 160; sourceItem: flatSrc; sourceRect: Qt.rect(0, 0, flatRoot.width, 160); textureMirroring: ShaderEffectSource.MirrorVertically; live: root.active && root.visible; hideSource: false }
            ShaderEffectSource { x: 0; y: flatRoot.height; width: flatRoot.width; height: 160; sourceItem: flatSrc; sourceRect: Qt.rect(0, flatRoot.height - 160, flatRoot.width, 160); textureMirroring: ShaderEffectSource.MirrorVertically; live: root.active && root.visible; hideSource: false }

            Item {
                id: bd
                width: flatRoot.width
                height: flatRoot.height

                Rectangle {
                    anchors.fill: parent
                    color: root.darkMode ? "#141418" : "#d8dce2"
                }

                Image {
                    id: wpShown
                    anchors.fill: parent
                    source: flatRoot.wpPath !== "" ? ("file://" + flatRoot.wpPath) : ""
                    visible: status === Image.Ready
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: bd.width
                    smooth: true
                }

                readonly property var activeMon: {
                    var ms = root.hub ? (root.hub.monData || []) : [];
                    var sName = root.screen ? root.screen.name : "";
                    for (var i = 0; i < ms.length; i++) {
                        if (ms[i].name === sName) return ms[i];
                    }
                    return null;
                }
                readonly property int activeWsId: activeMon && activeMon.activeWorkspace ? activeMon.activeWorkspace.id : -1
                readonly property real monX: activeMon ? activeMon.x : 0
                readonly property real monY: activeMon ? activeMon.y : 0

                // Delayed window list so closing windows set want=null first and finish
                // any in-flight ScreencopyView frame before the delegate is destroyed.
                property var delayedClients: []
                Timer {
                    id: clientPruneTimer
                    interval: 450
                    onTriggered: bd.syncClients(true)
                }
                function syncClients(prune) {
                    var live = root.hub ? (root.hub.glassClients || []) : [];
                    if (prune || delayedClients.length === 0) {
                        delayedClients = live;
                        return;
                    }
                    var liveMap = {};
                    for (var i = 0; i < live.length; i++) liveMap[live[i].address] = live[i];
                    var merged = live.slice();
                    var removed = false;
                    for (var j = 0; j < delayedClients.length; j++) {
                        if (!liveMap[delayedClients[j].address]) {
                            merged.push(delayedClients[j]);
                            removed = true;
                        }
                    }
                    delayedClients = merged;
                    if (removed) clientPruneTimer.restart();
                }
                Connections {
                    target: root.hub
                    function onGlassClientsChanged() { bd.syncClients(false); }
                }
                Component.onCompleted: bd.syncClients(true)

                Repeater {
                    model: bd.delayedClients
                    delegate: GlassCapture {
                        required property var modelData
                        readonly property bool onThisScreen: bd.activeMon !== null
                            && modelData.workspace && modelData.workspace.id === bd.activeWsId
                            && modelData.mapped && !modelData.hidden
                        readonly property string addrKey: String(modelData.address || "").replace(/^0x/, "")
                        readonly property bool isClosing: root.hub && root.hub.closingWins && root.hub.closingWins[addrKey] === true
                        readonly property var tlObj: (root.active && root.visible && onThisScreen && !isClosing && root.hub)
                            ? (root.hub.tlTick >= 0 ? root.hub.tlFor(modelData.address) : null)
                            : null

                        x: modelData.at ? (modelData.at[0] - bd.monX) : 0
                        y: modelData.at ? (modelData.at[1] - bd.monY) : 0
                        width: modelData.size ? modelData.size[0] : 0
                        height: modelData.size ? modelData.size[1] : 0
                        visible: onThisScreen && width > 2 && height > 2
                        glassOn: root.active && root.visible
                        want: (root.active && root.visible && onThisScreen && !isClosing && !(root.hub && root.hub.captureQuiet)) ? tlObj : null
                        wantLive: root.active && root.visible && onThisScreen && !isClosing && !(root.hub && root.hub.glassHold)
                    }
                }
            }
        }
    }

    // Blurred + refracted glass shader output
    Loader {
        id: shaderLoader
        anchors.fill: parent
        active: glassBackdrop.status === Loader.Ready && glassBackdrop.item !== null && root.width > 4 && root.height > 4
        sourceComponent: Item {
            id: dg
            anchors.fill: parent

            readonly property real padPx: 30
            readonly property real margin: 72
            readonly property real ds: root.blurRadius >= 8 ? 0.5 : 1.0
            readonly property real bn: Math.min(1.0, root.blurRadius * 1.5 * ds / 64.0)

            // Map dock's top-left corner into screen coordinates
            property real dockScreenX: (glassBackdrop.item.width - root.width) / 2
            property real dockScreenY: glassBackdrop.item.height - root.height - 8
            function syncPos() {
                if (!root.parent || !glassBackdrop.item) return;
                var win = root.QsWindow ? root.QsWindow.window : null;
                if (win) {
                    var p = root.mapToItem(win.contentItem, 0, 0);
                    var winX = win.anchors.left ? win.margins.left
                             : (win.anchors.right ? (glassBackdrop.item.width - win.width - win.margins.right)
                                                  : (glassBackdrop.item.width - win.width) / 2);
                    var winY = win.anchors.top ? win.margins.top
                             : (win.anchors.bottom ? (glassBackdrop.item.height - win.height - win.margins.bottom)
                                                   : (glassBackdrop.item.height - win.height) / 2);
                    dockScreenX = winX + p.x;
                    dockScreenY = winY + p.y;
                }
            }
            Connections {
                target: root
                enabled: root.active && root.visible
                function onXChanged() { dg.syncPos() }
                function onYChanged() { dg.syncPos() }
                function onWidthChanged() { dg.syncPos() }
                function onHeightChanged() { dg.syncPos() }
                function onVisibleChanged() { if (root.visible) dg.syncPos() }
            }
            Component.onCompleted: syncPos()

            readonly property real capW: Math.ceil((root.width + 2 * (padPx + margin)) / 64) * 64
            readonly property real capH: root.height + 2 * (padPx + margin)
            readonly property real capX: dockScreenX - padPx - margin
            readonly property real capY: dockScreenY - padPx - margin

            ShaderEffectSource {
                id: bsrc
                sourceItem: glassBackdrop.item
                hideSource: true
                live: root.active && root.visible
                visible: false
                sourceRect: Qt.rect(dg.capX, dg.capY, dg.capW, dg.capH)
                textureSize: Qt.size(Math.max(1, Math.round(dg.capW * dg.ds)), Math.max(1, Math.round(dg.capH * dg.ds)))
            }

            MultiEffect {
                id: bblurFx
                source: bsrc
                width: Math.max(1, Math.round(dg.capW * dg.ds))
                height: Math.max(1, Math.round(dg.capH * dg.ds))
                blurEnabled: true
                blurMax: 64
                blur: dg.bn
                autoPaddingEnabled: false
                visible: false
            }

            ShaderEffectSource {
                id: bblur
                sourceItem: bblurFx
                live: root.active && root.visible
                mipmap: true
                visible: false
            }

            ShaderEffect {
                id: glassFx
                visible: root.active && root.visible
                x: -dg.padPx
                y: -dg.padPx
                width: root.width + 2 * dg.padPx
                height: root.height + 2 * dg.padPx
                fragmentShader: root.shaderUrl
                onStatusChanged: {
                    if (status === ShaderEffect.Error) {
                        console.warn("[DockLiquidGlass] shader error:", log);
                    }
                }

                property variant src: bblur
                property vector2d itemSize: Qt.vector2d(width, height)
                property vector2d glassSize: Qt.vector2d(root.width, root.height)
                property vector2d srcSize: Qt.vector2d(dg.capW, dg.capH)
                property vector2d srcOffset: Qt.vector2d(dg.dockScreenX - dg.padPx - dg.capX,
                                                         dg.dockScreenY - dg.padPx - dg.capY)
                property real pad: dg.padPx
                property real radius: root.cornerRadius
                property real bezel: Math.min(root.height * 0.36, 26)
                property real thickness: 30 * root.liquidStrength
                property real dispersion: 0.06 * root.liquidStrength
                property real magnify: 0.08 * root.liquidStrength
                property real blurPx: 2.2
                property real tintMix: Math.min(0.68, Math.max(0.28, root.glassOpacity * 1.15))
                property real saturation: 1.25
                property real dark: root.darkMode ? 1.0 : 0.0
                property real debug: 0.0
                property real rim: 0.22
                property real grain: 0.008
                property real shadowAmt: 0.0
                property vector4d edgeTint: Qt.vector4d(root.edgeColor.r, root.edgeColor.g, root.edgeColor.b, 0.45)
            }
        }
    }
}
