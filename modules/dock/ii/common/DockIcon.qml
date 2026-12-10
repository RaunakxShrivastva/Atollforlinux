import shell.services as ShellIcons
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import stage.modules.common.functions
import stage.modules.common.widgets
import stage.services
import ".."
import "../../../../services" as Atoll

/**
 * Shared adaptive application icon used by every dock family.
 *
 * The icon source and its Material shape mask are intentionally shared with the ii dock:
 * favourite apps belong to the user, not to one panel family, so an app must not gain a
 * different visual identity merely because the active shell changes. This lives in its own
 * explicitly registered module: Quickshell's generated common-widgets registry is created at
 * startup and cannot safely discover a new public type during a hot reload.
 */
Item {
    id: root

    property string appId: ""
    property var desktopEntry: null
    property bool isRunning: true
    // Largest scale a parent transform will draw this icon at. Decode for it
    // once so magnification stays sharp; keep it constant while animating.
    property real renderScale: 1
    property real iconOpacity: isRunning ? 1.0 : (Config.options.dock.dimInactiveIcons ? 0.55 : 1.0)

    readonly property string iconPath: {
        const _ = TaskbarApps.iconThemeRevision;

        if (root.desktopEntry && root.desktopEntry.icon) {
            let path = ShellIcons.Icons.path(root.desktopEntry.icon, true).toString();
            if (path !== "" && !path.includes("image-missing"))
                return path;
        }

        if (root.appId) {
            let guessed = TaskbarApps.getCachedIcon(root.appId);
            if (guessed && guessed !== "image-missing") {
                let path = ShellIcons.Icons.path(guessed, true).toString();
                if (path !== "" && !path.includes("image-missing"))
                    return path;
            }
        }

        if (root.desktopEntry && root.desktopEntry.icon) {
            let guessed = AppSearch.guessIcon(root.desktopEntry.icon);
            if (guessed && guessed !== "image-missing") {
                let path = ShellIcons.Icons.path(guessed, true).toString();
                if (path !== "" && !path.includes("image-missing"))
                    return path;
            }
        }

        if (root.desktopEntry && root.desktopEntry.icon) {
            let qsPath = Quickshell.iconPath(root.desktopEntry.icon, "").toString();
            if (qsPath !== "") return qsPath;
        }
        if (root.appId) {
            let qsDirect = Quickshell.iconPath(root.appId, "").toString();
            if (qsDirect !== "") return qsDirect;
        }
        let fallback = root.desktopEntry?.icon || root.appId || "application-x-executable";
        let qsFb = Quickshell.iconPath(fallback, "").toString();
        if (qsFb !== "") return qsFb;
        return ShellIcons.Icons.path(fallback, "image-missing").toString();
    }

    readonly property bool isThemedIcon: {
        const path = root.iconPath.toString();
        if (path.includes("image-missing") || path.includes("application-x-executable") || path.includes("application-octet-stream"))
            return false;
        if (path.includes("/hicolor/") || path.includes("/pixmaps/"))
            return false;
        return path.includes("Tahoe-Glass") || path.includes("WhiteSur") || path.includes("Mkos-Big-Sur") || path.includes("macOS");
    }

    readonly property bool isMacIconTheme: (typeof Atoll !== "undefined" && Atoll.Settings.dockIconTheme === "macos")
    readonly property bool isSystemIconTheme: (typeof Atoll !== "undefined" && Atoll.Settings.dockIconTheme === "system")

    readonly property bool showAdaptivePlate: (typeof Atoll !== "undefined" ? (Atoll.Settings.dockEnableShapeMask === true) : (Config.options?.dock?.enableShapeMask === true)) && !root.isSystemIconTheme && !root.isThemedIcon

    MaterialShape {
        id: adaptiveBackground
        anchors.fill: parent
        shapeString: (Config.options?.dock?.shapeMask === "Circle") ? "Circle" : "Square"
        visible: root.showAdaptivePlate
        // The plate is the app's identity, the same whether it runs or not.
        color: Appearance.colors.colPrimaryContainer
    }

    Item {
        id: iconContent
        anchors.fill: parent
        readonly property real adaptiveMargin: root.showAdaptivePlate ? root.width * 0.16 : 0
        anchors.margins: adaptiveMargin

        IconImage {
            id: baseIcon
            anchors.fill: parent
            source: root.iconPath
            visible: !Config.options.dock.monochromeIcons
            opacity: root.iconOpacity
            asynchronous: false
            backer.cache: false
            backer.sourceSize: Qt.size(Math.ceil(parent.width * root.renderScale) + TaskbarApps.iconThemeRevision,
                Math.ceil(parent.height * root.renderScale) + TaskbarApps.iconThemeRevision)
            backer.mipmap: root.renderScale > 1

            layer.enabled: false // test layer disabling
            layer.textureSize: Qt.size(Math.ceil(width * root.renderScale), Math.ceil(height * root.renderScale))
            layer.effect: OpacityMask {
                maskSource: adaptiveBackground
            }

            Behavior on opacity {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
        }

        Desaturate {
            anchors.fill: parent
            source: baseIcon
            desaturation: 0.8
            visible: !root.isRunning && !Config.options.dock.monochromeIcons && Config.options.dock.dimInactiveIcons
            opacity: baseIcon.opacity
        }
    }

    Loader {
        active: Config.options.dock.monochromeIcons
        anchors.fill: iconContent
        sourceComponent: Item {
            Desaturate {
                id: monochromeSource
                anchors.fill: parent
                source: baseIcon
                desaturation: 0.8
                visible: false
            }
            ColorOverlay {
                anchors.fill: parent
                source: monochromeSource
                color: ColorUtils.transparentize(Appearance.colors.colPrimary,
                    Config.options.appearance.iconTintPercentage)
            }
        }
    }
}
