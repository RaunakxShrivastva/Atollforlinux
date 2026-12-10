import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../theme"
import "../services"

// Shelf tab: Left = Quick Share tile; Right = macOS-style file shelf cards with
// live image/type thumbnails, smooth horizontal scrolling, and persistent storage.
Item {
    id: root

    anchors.fill: parent
    anchors.margins: Metrics.padCard

    readonly property string shelfPath: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/atoll/shelf.json"
    property var shelfItems: []

    // Helper functions for file types
    function fileExt(path) {
        if (!path) return "";
        var name = path.split("/").pop();
        var dot = name.lastIndexOf(".");
        return dot > 0 ? name.substring(dot + 1).toLowerCase() : "";
    }

    function isImage(path) {
        var ext = root.fileExt(path);
        return ["png", "jpg", "jpeg", "gif", "webp", "svg", "bmp", "ico"].indexOf(ext) !== -1;
    }

    function isVideo(path) {
        var ext = root.fileExt(path);
        return ["mp4", "mkv", "webm", "mov", "avi", "flv", "m4v"].indexOf(ext) !== -1;
    }

    function isAudio(path) {
        var ext = root.fileExt(path);
        return ["mp3", "flac", "wav", "ogg", "m4a", "aac", "opus"].indexOf(ext) !== -1;
    }

    function isDocument(path) {
        var ext = root.fileExt(path);
        return ["pdf", "doc", "docx", "txt", "md", "rtf", "odt", "csv"].indexOf(ext) !== -1;
    }

    function isArchive(path) {
        var ext = root.fileExt(path);
        return ["zip", "tar", "gz", "bz2", "xz", "7z", "rar", "tgz"].indexOf(ext) !== -1;
    }

    function isCode(path) {
        var ext = root.fileExt(path);
        return ["py", "js", "ts", "qml", "c", "cpp", "h", "hpp", "sh", "json", "html", "css", "rs", "go", "lua"].indexOf(ext) !== -1;
    }

    // ---------------------------------------------------------------- left
    // FileShareView: Quick Share tile
    Item {
        id: tile
        height: parent.height
        width: Math.min(100, height)
        readonly property bool targeted: shareDrop.containsDrag

        Rectangle {
            anchors.fill: parent
            radius: Metrics.r12
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.35) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.20) }
            }
        }
        DashFrame {
            anchors.fill: parent
            radius: Metrics.r12
            lineWidth: 2.5
            strokeColor: tile.targeted ? Qt.rgba(0.04, 0.52, 1.0, 0.9) : Qt.rgba(1, 1, 1, 0.1)
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 5

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 42; implicitHeight: 42; radius: 21
                color: Qt.rgba(1, 1, 1, tile.targeted ? 0.14 : 0.09)
                SvgIcon {
                    anchors.centerIn: parent
                    iconName: "square.and.arrow.up"
                    size: 22
                    color: tile.targeted ? Colors.accent : Colors.textSecondary
                    scale: tile.targeted ? 1.06 : 1.0
                    Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: tile.width - 12
                text: QuickShareService.selected !== "" ? QuickShareService.selected : "Share"
                color: Qt.rgba(1, 1, 1, 0.8)
                elide: Text.ElideRight
                font.family: Typography.family
                font.pixelSize: Typography.s11
                font.weight: Typography.medium
                renderType: Text.QtRendering
            }
        }

        // Switch button
        Item {
            id: switchBtn
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 4
            width: 24; height: 24

            Rectangle {
                anchors.fill: parent
                radius: 6
                color: switchMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"
            }
            SvgIcon {
                anchors.centerIn: parent
                iconName: "switch.2"
                size: 12
                color: switchMouse.containsMouse ? Colors.accent : Colors.textSecondary
            }
            MouseArea {
                id: switchMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    QuickShareService.ensureDiscovered();
                    sharePopover.visible = !sharePopover.visible;
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.rightMargin: 26
            cursorShape: Qt.PointingHandCursor
            onClicked: if (QuickShareService.selected !== "") picker.running = true
        }

        DropArea {
            id: shareDrop
            anchors.fill: parent
            onDropped: drop => {
                var paths = root.pathsFromDrop(drop);
                if (paths.length > 0) QuickShareService.share(paths);
            }
        }
    }

    // --------------------------------------------------------------- right
    // The drop panel: small macOS-style cards, live thumbnails, smooth scrolling
    Item {
        id: panel
        anchors.left: tile.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: Metrics.gapM
        readonly property bool targeted: panelDrop.containsDrag

        Rectangle {
            anchors.fill: parent
            radius: 14
            color: Qt.rgba(0, 0, 0, 0.22)
            border.width: 1
            border.color: panel.targeted ? Qt.rgba(0.04, 0.52, 1.0, 0.8) : Qt.rgba(1, 1, 1, 0.08)
            Behavior on border.color { ColorAnimation { duration: 150 } }
        }

        DashFrame {
            anchors.fill: parent
            radius: 14
            lineWidth: 2.0
            visible: shelfItems.length === 0 || panel.targeted
            strokeColor: panel.targeted ? Qt.rgba(0.04, 0.52, 1.0, 0.9) : Qt.rgba(1, 1, 1, 0.12)
        }

        // Empty state
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 8
            visible: shelfItems.length === 0

            SvgIcon {
                Layout.alignment: Qt.AlignHCenter
                iconName: "tray.and.arrow.down"
                size: 28
                color: Qt.rgba(1, 1, 1, panel.targeted ? 0.95 : 0.45)
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Drop files anywhere to stash"
                color: Qt.rgba(1, 1, 1, 0.55)
                font.family: Typography.family
                font.pixelSize: Typography.s12
                font.weight: Typography.medium
                renderType: Text.QtRendering
            }
        }

        // Populated state
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 4
            visible: shelfItems.length > 0

            // Header bar: count + Clear all button
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                Layout.preferredHeight: 18

                Text {
                    text: root.shelfItems.length + (root.shelfItems.length === 1 ? " file" : " files")
                    color: Colors.textTertiary
                    font.family: Typography.family
                    font.pixelSize: Typography.s10
                    font.weight: Typography.medium
                    renderType: Text.QtRendering
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: clearLabel.implicitWidth + 12
                    implicitHeight: 18
                    radius: 9
                    color: clearMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

                    Text {
                        id: clearLabel
                        anchors.centerIn: parent
                        text: "Clear all"
                        color: clearMouse.containsMouse ? Colors.textPrimary : Colors.textTertiary
                        font.family: Typography.family
                        font.pixelSize: Typography.s10
                        font.weight: Typography.medium
                        renderType: Text.QtRendering
                    }
                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.shelfItems = [];
                            root.persist();
                        }
                    }
                }
            }

            // Scrollable cards container
            Flickable {
                id: cardFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: cardRow.implicitWidth + 10
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick

                WheelHandler {
                    target: cardFlick
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    orientation: Qt.Horizontal
                    onWheel: event => {
                        var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                        cardFlick.contentX = Math.max(0, Math.min(cardFlick.contentWidth - cardFlick.width, cardFlick.contentX - delta));
                    }
                }

                Row {
                    id: cardRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Repeater {
                        model: root.shelfItems

                        delegate: Rectangle {
                            id: card
                            required property var modelData
                            required property int index

                            width: 82
                            height: 94
                            radius: 10
                            color: cardMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                            border.width: 1
                            border.color: cardMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.09)
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            // Drag support to drag out to desktop / apps
                            Drag.active: cardMouse.drag.active
                            Drag.source: card
                            Drag.hotSpot.x: width / 2
                            Drag.hotSpot.y: height / 2
                            Drag.mimeData: { "text/uri-list": "file://" + card.modelData.path }

                            // Top thumbnail frame
                            Rectangle {
                                id: thumbFrame
                                anchors.top: parent.top
                                anchors.topMargin: 6
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 68
                                height: 52
                                radius: 8
                                color: Qt.rgba(0, 0, 0, 0.35)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.06)
                                clip: true

                                // Image thumbnail
                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    visible: root.isImage(card.modelData.path)
                                    source: visible ? "file://" + card.modelData.path : ""
                                    fillMode: Image.PreserveAspectCrop
                                    mipmap: true
                                    asynchronous: true
                                    cache: true
                                }

                                // Video icon
                                SvgIcon {
                                    anchors.centerIn: parent
                                    visible: root.isVideo(card.modelData.path)
                                    iconName: "film"
                                    size: 26
                                    color: "#5ac8fa"
                                }

                                // Audio icon
                                SvgIcon {
                                    anchors.centerIn: parent
                                    visible: root.isAudio(card.modelData.path)
                                    iconName: "music.note"
                                    size: 26
                                    color: "#ff2d55"
                                }

                                // Document / PDF icon
                                SvgIcon {
                                    anchors.centerIn: parent
                                    visible: root.isDocument(card.modelData.path)
                                    iconName: "doc.text"
                                    size: 26
                                    color: "#ff3b30"
                                }

                                // Archive icon
                                SvgIcon {
                                    anchors.centerIn: parent
                                    visible: root.isArchive(card.modelData.path)
                                    iconName: "doc.zipper"
                                    size: 26
                                    color: "#ff9f0a"
                                }

                                // Code icon
                                SvgIcon {
                                    anchors.centerIn: parent
                                    visible: root.isCode(card.modelData.path)
                                    iconName: "code"
                                    size: 24
                                    color: "#30d158"
                                }

                                // Generic fallback icon
                                SvgIcon {
                                    anchors.centerIn: parent
                                    visible: !root.isImage(card.modelData.path)
                                             && !root.isVideo(card.modelData.path)
                                             && !root.isAudio(card.modelData.path)
                                             && !root.isDocument(card.modelData.path)
                                             && !root.isArchive(card.modelData.path)
                                             && !root.isCode(card.modelData.path)
                                    iconName: "doc"
                                    size: 26
                                    color: "#a2845e"
                                }
                            }

                            // Bottom file name label
                            Text {
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 4
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - 8
                                height: 26
                                text: card.modelData.name
                                color: Colors.textPrimary
                                font.family: Typography.family
                                font.pixelSize: Typography.s10
                                font.weight: Typography.medium
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideMiddle
                                wrapMode: Text.WrapAnywhere
                                maximumLineCount: 2
                                renderType: Text.QtRendering
                            }

                            // Top-right close badge (shows on hover)
                            Rectangle {
                                id: closeBadge
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 3
                                width: 18
                                height: 18
                                radius: 9
                                z: 5
                                visible: cardMouse.containsMouse || xMouse.containsMouse
                                color: xMouse.containsMouse ? Colors.systemRed : Qt.rgba(0, 0, 0, 0.75)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.2)

                                SvgIcon {
                                    anchors.centerIn: parent
                                    iconName: "xmark"
                                    size: 8
                                    color: Colors.white
                                }
                                MouseArea {
                                    id: xMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.removeAt(card.index)
                                }
                            }

                            // Card click / drag area
                            MouseArea {
                                id: cardMouse
                                anchors.fill: parent
                                anchors.rightMargin: closeBadge.visible ? 18 : 0
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                drag.target: card
                                onClicked: openProc.launch(["xdg-open", card.modelData.path])
                            }
                        }
                    }
                }
            }
        }

        DropArea {
            id: panelDrop
            anchors.fill: parent
            onDropped: drop => root.addPaths(root.pathsFromDrop(drop))
        }
    }

    // ------------------------------------------------------------- popover
    Rectangle {
        id: sharePopover
        visible: false
        z: 10
        width: 260
        height: popCol.implicitHeight + 24
        anchors.left: tile.left
        anchors.top: tile.bottom
        anchors.topMargin: 6
        radius: 12
        color: Qt.rgba(0.11, 0.11, 0.12, 0.98)
        border.width: 1
        border.color: Colors.hairline

        MouseArea {
            anchors.fill: parent
            z: -1
            onClicked: {}
        }

        ColumnLayout {
            id: popCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Text {
                text: "Quick Share"
                color: Colors.textPrimary
                font.family: Typography.family
                font.pixelSize: Typography.s12
                font.weight: Typography.bold
                renderType: Text.QtRendering
            }

            Repeater {
                model: QuickShareService.available
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 26
                    radius: 6
                    color: rowMouse.containsMouse ? Colors.fillHover : "transparent"

                    SvgIcon {
                        anchors.left: parent.left
                        anchors.leftMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "checkmark"
                        size: 11
                        visible: QuickShareService.selected === modelData.id
                        color: Colors.accent
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.id
                        color: Colors.textPrimary
                        font.family: Typography.family
                        font.pixelSize: Typography.s11
                        renderType: Text.QtRendering
                    }
                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            QuickShareService.select(modelData.id);
                            sharePopover.visible = false;
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Colors.hairline }

            Text {
                Layout.fillWidth: true
                text: "Currently: " + (QuickShareService.selected !== "" ? QuickShareService.selected : "—")
                      + "\nFiles dropped on the tile will be shared via this service"
                color: Colors.textSecondary
                wrapMode: Text.WordWrap
                font.family: Typography.family
                font.pixelSize: Typography.s10
                renderType: Text.QtRendering
            }
        }
    }

    // ------------------------------------------------------------- helpers
    function removeAt(index) {
        var next = root.shelfItems.slice();
        next.splice(index, 1);
        root.shelfItems = next;
        root.persist();
    }

    function addPaths(paths) {
        if (!paths || paths.length === 0) return;
        var next = root.shelfItems.slice();
        for (var i = 0; i < paths.length; i++) {
            var p = paths[i];
            var dup = false;
            for (var j = 0; j < next.length; j++) {
                if (next[j].path === p) { dup = true; break; }
            }
            if (dup) continue;
            var trimmed = p.replace(/\/+$/, "");
            var name = trimmed.split("/").pop();
            next.push({ name: name !== "" ? name : p, path: p });
        }
        root.shelfItems = next;
        root.persist();
    }

    function pathsFromDrop(drop) {
        var out = [];
        var urls = drop.urls || [];
        for (var i = 0; i < urls.length; i++) {
            var s = urls[i].toString();
            if (s.startsWith("file://")) {
                var p = decodeURIComponent(s.substring(7));
                if (p !== "") out.push(p);
            } else if (s.startsWith("/")) {
                out.push(s);
            }
        }
        return out;
    }

    function persist() {
        saveProc.command = [
            "bash", "-c",
            "mkdir -p \"$(dirname '" + root.shelfPath + "')\" && printf %s '" + JSON.stringify(root.shelfItems).replace(/'/g, "'\\''") + "' > '" + root.shelfPath + "'"
        ];
        saveProc.running = true;
    }

    Process {
        id: loadProc
        command: ["bash", "-c", "cat '" + root.shelfPath + "' 2>/dev/null || true"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var txt = this.text.trim();
                if (txt.length > 0) {
                    try {
                        var parsed = JSON.parse(txt);
                        if (Array.isArray(parsed)) root.shelfItems = parsed;
                    } catch (e) {}
                }
            }
        }
    }

    Process { id: saveProc }

    Process {
        id: picker
        command: ["zenity", "--file-selection", "--multiple", "--separator=\n"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.trim().split("\n").filter(p => p !== "");
                if (lines.length > 0) QuickShareService.share(lines);
            }
        }
    }

    Process {
        id: openProc
        function launch(cmd) {
            command = ["sh", "-c", "\"$@\" >/dev/null 2>&1 &", "sh"].concat(cmd);
            running = true;
        }
    }

    onVisibleChanged: if (visible) QuickShareService.ensureDiscovered()
    Component.onCompleted: if (visible) QuickShareService.ensureDiscovered()
}
