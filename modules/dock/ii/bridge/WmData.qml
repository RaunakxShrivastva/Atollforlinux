pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Ryoku.Ui.Singletons

// Compatibility shapes used by the copied dock services, derived entirely
// from the neutral window-manager state.
Singleton {
    id: root

    readonly property var outputs: {
        const nativeOutputs = (typeof Wm !== "undefined" && Wm?.outputs) || [];
        const workspaces = (typeof Wm !== "undefined" && Wm?.workspaces) || [];
        const result = [];
        for (let i = 0; i < nativeOutputs.length; i++) {
            const output = nativeOutputs[i];
            let specialName = "";
            for (let j = 0; j < workspaces.length; j++) {
                const workspace = workspaces[j];
                if (workspace.special === true && workspace.active === true
                        && (workspace.output === "" || workspace.output === output.name)) {
                    specialName = workspace.name;
                    break;
                }
            }
            result.push({
                "name": output.name,
                "model": output.model ?? "",
                "make": output.make ?? "",
                "activeWorkspace": { "id": output.activeWorkspace ?? "" },
                "specialWorkspace": { "name": specialName }
            });
        }
        return result;
    }

    readonly property var windows: (typeof Wm !== "undefined" && Wm?.windows) || []
    readonly property var focusedWorkspace: (typeof Wm !== "undefined" && Wm?.focusedWorkspace) || null

    function toplevelOnScreen(toplevel) {
        if (!toplevel)
            return false;
        for (const window of root.windows) {
            if (window.toplevel === toplevel)
                return window.output !== "";
        }
        return true;
    }

    function outputHasFullscreen(name) {
        return (typeof Wm !== "undefined" && Wm?.outputHasFullscreen) ? Wm.outputHasFullscreen(name) : false;
    }

    function clientsForWorkspace(workspaceId) {
        return (typeof Wm !== "undefined" && Wm?.windowsOnWorkspace) ? Wm.windowsOnWorkspace(workspaceId) : [];
    }
}
