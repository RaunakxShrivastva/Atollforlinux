import QtQuick
import QtQuick.Layouts
import stage.modules.common.widgets
import ".."

RippleButton {
    id: root

    property real buttonSize: {
        if (typeof root.dockContent !== "undefined" && root.dockContent && root.dockContent.effectiveButtonSize)
            return root.dockContent.effectiveButtonSize;
        let item = parent;
        for (let depth = 0; item && depth < 6; depth++) {
            if (typeof item.dockContent !== "undefined" && item.dockContent && item.dockContent.effectiveButtonSize)
                return item.dockContent.effectiveButtonSize;
            if (typeof item.effectiveButtonSize !== "undefined")
                return item.effectiveButtonSize;
            item = item.parent;
        }
        return Appearance.sizes.dockButtonSize;
    }
    // Owned by DockContent's delegate wrapper. Specialized buttons only
    // consume this already-animated value.
    property real dockMagnificationScale: {
        let item = parent;
        for (let depth = 0; item && depth < 6; depth++) {
            if (typeof item._magnificationScale !== "undefined")
                return item._magnificationScale;
            item = item.parent;
        }
        return 1.0;
    }

    width: buttonSize
    height: buttonSize
    buttonRadius: Appearance.rounding.normal
    background.implicitWidth: buttonSize
    background.implicitHeight: buttonSize
    padding: 0

    rippleEnabled: false
    colBackground: "transparent"
    colBackgroundHover: "transparent"
    colBackgroundToggled: "transparent"
    colBackgroundToggledHover: "transparent"
}
