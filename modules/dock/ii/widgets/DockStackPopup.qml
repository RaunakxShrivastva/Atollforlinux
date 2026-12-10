import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Io
import stage.services
import Ryoku.Ui.Singletons
import stage.modules.common.widgets
import ".."

Item {
    id: root

    property string folderPath: ""
    property string currentPath: folderPath
    property var pathHistory: []
    property Item anchorItem: null
    property Item geometryItem: anchorItem
    property int maxItems: 9999

    property bool active: false
    property bool isClosing: false

    property string viewMode: "grid" // "grid" or "list"
    property string currentCategory: "all" // "all", "folders", "images", "docs", "archives", "media"
    property string searchQuery: ""

    signal folderChosen(string newPath)

    readonly property string currentFolderName: {
        if (!currentPath) return "";
        const parts = currentPath.split("/").filter(s => s.length > 0);
        return parts.length > 0 ? parts[parts.length - 1] : currentPath;
    }

    onFolderPathChanged: {
        if (!root.active) {
            root.currentPath = root.folderPath;
            root.pathHistory = [];
        }
    }

    function open() {
        if (root.active && !root.isClosing) return;
        root.currentPath = root.folderPath;
        root.pathHistory = [];
        root.searchQuery = "";
        root.currentCategory = "all";
        root.isClosing = false;
        root.active = true;
    }

    function close() {
        if (!root.active || root.isClosing) return;
        root.isClosing = true;
        closeTimer.restart();
    }

    function toggle() {
        if (root.active && !root.isClosing) {
            root.close();
        } else {
            root.open();
        }
    }

    function enterDir(newPath) {
        if (!newPath) return;
        let hist = root.pathHistory.slice();
        hist.push(root.currentPath);
        root.pathHistory = hist;
        root.currentPath = newPath;
        root.searchQuery = "";
    }

    function goBack() {
        if (root.pathHistory.length > 0) {
            let hist = root.pathHistory.slice();
            const prev = hist.pop();
            root.pathHistory = hist;
            root.currentPath = prev;
            root.searchQuery = "";
        } else {
            root.currentPath = root.folderPath;
        }
    }

    function openFile(filePath) {
        root.close();
        Spawn.runApp(["xdg-open", filePath], { label: "file" });
    }

    function formatSize(bytes) {
        if (bytes === undefined || bytes === null || bytes <= 0) return "";
        if (bytes < 1024) return bytes + " B";
        if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + " KB";
        if (bytes < 1024 * 1024 * 1024) return (bytes / (1024 * 1024)).toFixed(1) + " MB";
        return (bytes / (1024 * 1024 * 1024)).toFixed(1) + " GB";
    }

    function formatDate(d) {
        if (!d) return "";
        const date = new Date(d);
        const now = new Date();
        const diffMs = now.getTime() - date.getTime();
        const diffMins = Math.floor(diffMs / 60000);
        if (diffMins < 1) return Translation.tr("Just now");
        if (diffMins < 60) return diffMins + "m ago";
        const diffHours = Math.floor(diffMins / 60);
        if (diffHours < 24) return diffHours + "h ago";
        const diffDays = Math.floor(diffHours / 24);
        if (diffDays === 1) return Translation.tr("Yesterday");
        if (diffDays < 7) return diffDays + "d ago";
        return date.toLocaleDateString();
    }

    function isImageFile(path) {
        return /\.(png|jpe?g|webp|gif|svg|bmp|ico)$/i.test(path);
    }

    function getFileIcon(name, isDir) {
        if (isDir) return "folder";
        const ext = name.split(".").pop().toLowerCase();
        if (["png", "jpg", "jpeg", "webp", "gif", "svg", "bmp", "ico"].includes(ext)) return "image";
        if (["mp3", "flac", "wav", "m4a", "ogg"].includes(ext)) return "music_note";
        if (["mp4", "mkv", "mov", "webm", "avi"].includes(ext)) return "movie";
        if (["pdf"].includes(ext)) return "picture_as_pdf";
        if (["zip", "tar", "gz", "7z", "rar", "bz2", "xz"].includes(ext)) return "folder_zip";
        if (["txt", "md", "json", "qml", "py", "js", "sh", "c", "cpp", "html", "css"].includes(ext)) return "code";
        if (["doc", "docx", "odt", "rtf", "xls", "xlsx", "ppt", "pptx", "csv"].includes(ext)) return "description";
        return "insert_drive_file";
    }

    function getIconColor(name, isDir) {
        if (isDir) return "#ffffff";
        const ext = name.split(".").pop().toLowerCase();
        if (["pdf"].includes(ext)) return "#f87171";
        if (["zip", "tar", "gz", "7z", "rar", "bz2", "xz"].includes(ext)) return "#f59e0b";
        if (["mp3", "flac", "wav", "m4a"].includes(ext)) return "#fbbf24";
        if (["mp4", "mkv", "mov", "webm"].includes(ext)) return "#c084fc";
        if (["txt", "md", "json", "qml", "py", "js", "sh", "c", "cpp"].includes(ext)) return "#34d399";
        if (["doc", "docx", "xls", "xlsx", "ppt", "pptx"].includes(ext)) return "#e2e8f0";
        return "#cbd5e1";
    }

    Timer {
        id: closeTimer
        interval: 160
        onTriggered: {
            root.active = false;
            root.isClosing = false;
        }
    }

    // Process for native folder selection dialog (zenity)
    Process {
        id: folderPickerProc
        command: ["zenity", "--file-selection", "--directory", "--title=Choose Folder for Dock", "--filename=" + (root.currentPath || Quickshell.env("HOME")) + "/"]
        stdout: SplitParser {
            onRead: data => {
                const picked = data.trim();
                if (picked.length > 0) {
                    root.folderChosen(picked);
                    root.folderPath = picked;
                    root.currentPath = picked;
                    root.pathHistory = [];
                }
            }
        }
    }

    // Directory contents watcher
    FolderListModel {
        id: folderModel
        folder: root.active && root.currentPath ? ("file://" + root.currentPath) : ""
        showDirs: root.currentCategory === "all" || root.currentCategory === "folders"
        showFiles: root.currentCategory !== "folders"
        showHidden: false
        showDotAndDotDot: false
        sortField: FolderListModel.Time
        sortReversed: true
        nameFilters: {
            const q = root.searchQuery.trim();
            if (q.length > 0) return ["*" + q + "*"];
            switch (root.currentCategory) {
                case "images":
                    return ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.gif", "*.svg", "*.bmp", "*.ico"];
                case "docs":
                    return ["*.pdf", "*.doc", "*.docx", "*.txt", "*.md", "*.csv", "*.xlsx", "*.pptx", "*.odt"];
                case "archives":
                    return ["*.zip", "*.tar", "*.gz", "*.7z", "*.rar", "*.bz2", "*.xz"];
                case "media":
                    return ["*.mp3", "*.flac", "*.wav", "*.m4a", "*.mp4", "*.mkv", "*.mov", "*.webm"];
                default:
                    return ["*"];
            }
        }
    }

    Loader {
        id: popupLoader
        active: root.active
        sourceComponent: PopupWindow {
            id: folderWindow
            visible: true
            color: "transparent"

            implicitWidth: 490
            implicitHeight: 570

            readonly property real dockWindowWidth: anchorItem?.QsWindow?.window?.width ?? 1600

            anchor {
                window: root.anchorItem ? root.anchorItem.QsWindow.window : null
                adjustment: PopupAdjustment.None
                onAnchoring: {
                    const item = root.geometryItem || root.anchorItem;
                    if (!item) return;

                    const topLeft = item.mapToItem(null, 0, 0);
                    const bottomRight = item.mapToItem(null, item.width, item.height);
                    const centerX = (topLeft.x + bottomRight.x) / 2;
                    const topY = Math.min(topLeft.y, bottomRight.y);

                    const targetX = Math.round(centerX - folderWindow.implicitWidth / 2);
                    const clampedX = Math.max(16, Math.min(folderWindow.dockWindowWidth - folderWindow.implicitWidth - 16, targetX));
                    
                    anchor.rect.x = clampedX;
                    anchor.rect.y = Math.round(topY - folderWindow.implicitHeight - 12);
                }
            }

            FocusGrab {
                id: focusGrab
                active: root.active && !root.isClosing
                windows: [folderWindow, root.anchorItem?.QsWindow?.window].filter(Boolean)
                onCleared: root.close()
            }

            // Dismiss when clicking outside
            MouseArea {
                anchors.fill: parent
                z: 0
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: root.close()
            }

            // ── Main Liquid Glass Card ──────────────────────────────────────
            Rectangle {
                id: card
                anchors.fill: parent
                z: 1
                radius: 20
                color: Qt.rgba(0.11, 0.11, 0.11, 0.88)
                border.color: Qt.rgba(1, 1, 1, 0.20)
                border.width: 1

                scale: root.isClosing ? 0.92 : 1.0
                opacity: root.isClosing ? 0.0 : 1.0
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 140 } }

                layer.enabled: true
                layer.effect: DropShadow {
                    radius: 28
                    samples: 28
                    color: Qt.rgba(0, 0, 0, 0.65)
                    verticalOffset: 6
                }

                // Inner content layout
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10

                    // ── 1. Header Row ─────────────────────────────────────────
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        // Back Button (shown if in subfolder)
                        Rectangle {
                            visible: root.pathHistory.length > 0
                            implicitWidth: 32
                            implicitHeight: 32
                            radius: 16
                            color: backMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.08)
                            border.color: Qt.rgba(1, 1, 1, 0.15)
                            border.width: 1

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "arrow_back"
                                iconSize: 18
                                color: "white"
                            }

                            MouseArea {
                                id: backMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.goBack()
                            }
                        }

                        // Folder Glyph Badge (Neutral Apple Frosted Glass)
                        Rectangle {
                            implicitWidth: 36
                            implicitHeight: 36
                            radius: 11
                            color: Qt.rgba(1, 1, 1, 0.14)
                            border.color: Qt.rgba(1, 1, 1, 0.22)
                            border.width: 1

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: root.currentFolderName.toLowerCase() === "downloads" ? "download" : "folder"
                                iconSize: 20
                                color: "white"
                            }
                        }

                        // Folder Name & File Count
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            StyledText {
                                Layout.fillWidth: true
                                text: root.currentFolderName
                                color: "white"
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: Translation.tr("%1 items").arg(folderModel.count)
                                color: Qt.rgba(1, 1, 1, 0.55)
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }

                        // Header Actions Group:
                        Row {
                            spacing: 6

                            // Toggle View Mode (Grid vs List)
                            Rectangle {
                                implicitWidth: 32
                                implicitHeight: 32
                                radius: 16
                                color: modeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.08)
                                border.color: Qt.rgba(1, 1, 1, 0.15)
                                border.width: 1

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: root.viewMode === "grid" ? "format_list_bulleted" : "grid_view"
                                    iconSize: 17
                                    color: "white"
                                }

                                MouseArea {
                                    id: modeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.viewMode = (root.viewMode === "grid" ? "list" : "grid")
                                }
                            }

                            // Choose Custom Folder Button
                            Rectangle {
                                implicitWidth: 32
                                implicitHeight: 32
                                radius: 16
                                color: pickMouse.containsMouse ? Qt.rgba(0.20, 0.65, 0.40, 0.9) : Qt.rgba(1, 1, 1, 0.08)
                                border.color: Qt.rgba(1, 1, 1, 0.15)
                                border.width: 1

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "folder_managed"
                                    iconSize: 17
                                    color: "white"
                                }

                                MouseArea {
                                    id: pickMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: folderPickerProc.running = true
                                }
                            }

                            // Open in System File Manager Button
                            Rectangle {
                                implicitWidth: 32
                                implicitHeight: 32
                                radius: 16
                                color: openFmMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.08)
                                border.color: Qt.rgba(1, 1, 1, 0.15)
                                border.width: 1

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "open_in_new"
                                    iconSize: 16
                                    color: "white"
                                }

                                MouseArea {
                                    id: openFmMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.close();
                                        Spawn.runApp(["xdg-open", root.currentPath], { label: "folder" });
                                    }
                                }
                            }

                            // Close Button
                            Rectangle {
                                implicitWidth: 32
                                implicitHeight: 32
                                radius: 16
                                color: closeBtnMouse.containsMouse ? Qt.rgba(0.9, 0.2, 0.2, 0.8) : Qt.rgba(1, 1, 1, 0.08)
                                border.color: Qt.rgba(1, 1, 1, 0.15)
                                border.width: 1

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "close"
                                    iconSize: 16
                                    color: "white"
                                }

                                MouseArea {
                                    id: closeBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.close()
                                }
                            }
                        }
                    }

                    // ── 2. Search & Filter Bar ────────────────────────────────
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        radius: 10
                        color: Qt.rgba(1, 1, 1, 0.06)
                        border.color: searchInput.activeFocus ? Qt.rgba(1, 1, 1, 0.50) : Qt.rgba(1, 1, 1, 0.12)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 8

                            MaterialSymbol {
                                text: "search"
                                iconSize: 17
                                color: Qt.rgba(1, 1, 1, 0.45)
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                text: root.searchQuery
                                color: "white"
                                font.pixelSize: 12
                                selectByMouse: true
                                clip: true
                                onTextChanged: root.searchQuery = text

                                StyledText {
                                    anchors.fill: parent
                                    text: Translation.tr("Search files in %1...").arg(root.currentFolderName)
                                    color: Qt.rgba(1, 1, 1, 0.35)
                                    font.pixelSize: 12
                                    visible: !parent.text && !parent.activeFocus
                                }
                            }

                            MaterialSymbol {
                                visible: searchInput.text.length > 0
                                text: "cancel"
                                iconSize: 16
                                color: Qt.rgba(1, 1, 1, 0.6)
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        searchInput.text = "";
                                        root.searchQuery = "";
                                    }
                                }
                            }
                        }
                    }

                    // ── 3. Category Filter Chips ──────────────────────────────
                    Flickable {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        contentWidth: chipsRow.width
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true

                        Row {
                            id: chipsRow
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "all", label: Translation.tr("All"), icon: "folder_open" },
                                    { id: "folders", label: Translation.tr("Folders"), icon: "folder" },
                                    { id: "images", label: Translation.tr("Images"), icon: "image" },
                                    { id: "docs", label: Translation.tr("Docs"), icon: "description" },
                                    { id: "archives", label: Translation.tr("Archives"), icon: "folder_zip" },
                                    { id: "media", label: Translation.tr("Media"), icon: "movie" }
                                ]

                                delegate: Rectangle {
                                    id: chip
                                    required property var modelData
                                    property bool isSelected: root.currentCategory === chip.modelData.id
                                    height: 26
                                    width: chipRow.implicitWidth + 18
                                    radius: 13
                                    color: isSelected 
                                        ? Qt.rgba(1, 1, 1, 0.90) 
                                        : (chipMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                    border.color: isSelected ? Qt.rgba(1, 1, 1, 0.95) : Qt.rgba(1, 1, 1, 0.16)
                                    border.width: 1

                                    RowLayout {
                                        id: chipRow
                                        anchors.centerIn: parent
                                        spacing: 4

                                        MaterialSymbol {
                                            text: chip.modelData.icon
                                            iconSize: 13
                                            color: chip.isSelected ? "#1c1c1e" : Qt.rgba(1, 1, 1, 0.7)
                                        }

                                        StyledText {
                                            text: chip.modelData.label
                                            color: chip.isSelected ? "#1c1c1e" : Qt.rgba(1, 1, 1, 0.75)
                                            font.pixelSize: 11
                                            font.weight: chip.isSelected ? Font.DemiBold : Font.Normal
                                        }
                                    }

                                    MouseArea {
                                        id: chipMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.currentCategory = chip.modelData.id;
                                            searchInput.text = "";
                                            root.searchQuery = "";
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── 4. Main Scrollable Files View ─────────────────────────
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        // Empty State:
                        ColumnLayout {
                            anchors.centerIn: parent
                            visible: folderModel.count === 0
                            spacing: 8

                            MaterialSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                text: "folder_open"
                                iconSize: 42
                                color: Qt.rgba(1, 1, 1, 0.25)
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: root.searchQuery.length > 0 
                                    ? Translation.tr('No files match "%1"').arg(root.searchQuery)
                                    : Translation.tr("Folder is empty")
                                color: Qt.rgba(1, 1, 1, 0.6)
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: Translation.tr("Try clearing your search or filter")
                                color: Qt.rgba(1, 1, 1, 0.35)
                                font.pixelSize: 11
                            }
                        }

                        // View Mode: GRID
                        GridView {
                            id: gridView
                            anchors.fill: parent
                            visible: root.viewMode === "grid" && folderModel.count > 0
                            cellWidth: Math.floor(width / 4)
                            cellHeight: 116
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: folderModel

                            delegate: Item {
                                id: gridItem
                                required property string fileName
                                required property string filePath
                                required property bool fileIsDir
                                required property var fileSize
                                required property var fileModified

                                width: gridView.cellWidth
                                height: gridView.cellHeight

                                Rectangle {
                                    id: gridCard
                                    anchors.centerIn: parent
                                    width: parent.width - 8
                                    height: parent.height - 8
                                    radius: 12
                                    color: gridMouse.containsMouse 
                                        ? Qt.rgba(1, 1, 1, 0.12) 
                                        : (fileIsDir ? Qt.rgba(1, 1, 1, 0.04) : "transparent")
                                    border.color: gridMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.2) : "transparent"
                                    border.width: 1

                                    scale: gridMouse.pressed ? 0.96 : (gridMouse.containsMouse ? 1.03 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 100 } }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        spacing: 4

                                        // Icon / Thumbnail Box
                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            width: 48
                                            height: 48
                                            radius: 13
                                            color: fileIsDir ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08)
                                            border.color: Qt.rgba(1, 1, 1, 0.16)
                                            border.width: 1
                                            clip: true

                                            // Real image thumbnail for images
                                            Image {
                                                anchors.fill: parent
                                                visible: !fileIsDir && root.isImageFile(filePath)
                                                source: visible ? ("file://" + filePath) : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                sourceSize.width: 96
                                                sourceSize.height: 96
                                            }

                                            // Symbolic Icon
                                            MaterialSymbol {
                                                anchors.centerIn: parent
                                                visible: fileIsDir || !root.isImageFile(filePath)
                                                text: root.getFileIcon(fileName, fileIsDir)
                                                iconSize: 26
                                                color: root.getIconColor(fileName, fileIsDir)
                                            }
                                        }

                                        // File Name
                                        StyledText {
                                            Layout.fillWidth: true
                                            text: fileName
                                            color: "white"
                                            font.pixelSize: 11
                                            font.weight: Font.Normal
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideMiddle
                                            maximumLineCount: 2
                                            wrapMode: Text.WrapAnywhere
                                        }
                                    }

                                    MouseArea {
                                        id: gridMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (fileIsDir) {
                                                root.enterDir(filePath);
                                            } else {
                                                root.openFile(filePath);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // View Mode: LIST
                        ListView {
                            id: listView
                            anchors.fill: parent
                            visible: root.viewMode === "list" && folderModel.count > 0
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            spacing: 2
                            model: folderModel

                            delegate: Rectangle {
                                id: listRow
                                required property string fileName
                                required property string filePath
                                required property bool fileIsDir
                                required property var fileSize
                                required property var fileModified

                                width: listView.width
                                height: 44
                                radius: 10
                                color: listMouse.containsMouse 
                                    ? Qt.rgba(1, 1, 1, 0.10) 
                                    : (fileIsDir ? Qt.rgba(1, 1, 1, 0.03) : "transparent")
                                border.color: listMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 10

                                    // Thumbnail / Icon
                                    Rectangle {
                                        implicitWidth: 30
                                        implicitHeight: 30
                                        radius: 8
                                        color: fileIsDir ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08)
                                        border.color: Qt.rgba(1, 1, 1, 0.16)
                                        border.width: 1
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            visible: !fileIsDir && root.isImageFile(filePath)
                                            source: visible ? ("file://" + filePath) : ""
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            sourceSize.width: 60
                                            sourceSize.height: 60
                                        }

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            visible: fileIsDir || !root.isImageFile(filePath)
                                            text: root.getFileIcon(fileName, fileIsDir)
                                            iconSize: 18
                                            color: root.getIconColor(fileName, fileIsDir)
                                        }
                                    }

                                    // Details (Name + Size/Date)
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: fileName
                                            color: "white"
                                            font.pixelSize: 12
                                            font.weight: fileIsDir ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideMiddle
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: fileIsDir 
                                                ? Translation.tr("Folder") 
                                                : ((root.formatSize(fileSize) ? root.formatSize(fileSize) + " · " : "") + root.formatDate(fileModified))
                                            color: Qt.rgba(1, 1, 1, 0.45)
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }
                                    }

                                    // Right Action Chevron / Open Icon
                                    MaterialSymbol {
                                        visible: listMouse.containsMouse
                                        text: fileIsDir ? "chevron_right" : "open_in_new"
                                        iconSize: 16
                                        color: Qt.rgba(1, 1, 1, 0.6)
                                    }
                                }

                                MouseArea {
                                    id: listMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (fileIsDir) {
                                            root.enterDir(filePath);
                                        } else {
                                            root.openFile(filePath);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
