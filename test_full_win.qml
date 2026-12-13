
import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
    PanelWindow {
        id: testWin
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "test-overlay"

        Rectangle {
            id: clickBox
            x: 200
            y: 0
            width: 200
            height: 40
            color: "red"
        }

        mask: Region {
            item: clickBox
        }

        Component.onCompleted: {
            console.log("Window created with dimensions:", width, height);
            Quickshell.exit(0);
        }
    }
}
