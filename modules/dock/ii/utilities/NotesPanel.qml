import QtQuick
import QtQuick.Layouts
import stage.modules.common.functions
import stage.modules.common.widgets
import stage.services
import Ryoku.Ui.Singletons
import "../../../../services" as AtollServices
import "../clock"
import ".."

/**
 * Sticky Notes liquid-glass panel.
 * Stack Mode: Shows stacked / cascading sticky notes cards.
 * Detail Mode: Focuses into an individual note for full editing and color customization.
 * Notes auto-save immediately to AtollServices.Settings.
 */
Item {
    id: panel

    property var host: null
    readonly property var tile: panel.host?.tile ?? null

    implicitWidth: 360
    implicitHeight: viewMode === "stack" ? Math.min(480, Math.max(220, stackContentHeight + 64)) : 380

    property string viewMode: "stack" // "stack" or "detail"
    property var activeNote: null

    function loadNotes() {
        if (typeof AtollServices !== "undefined" && AtollServices.Settings) {
            var saved = AtollServices.Settings.stickyNotes;
            if (Array.isArray(saved) && saved.length > 0) {
                return JSON.parse(JSON.stringify(saved));
            }
        }
        var defs = [
            { id: "1", title: "Welcome to Sticky Notes 📌", content: "Click any note to open and edit it.\nClick '< Stack' to fold it back into the stack!\nPick colors from the palette above.", color: "#ffe082", date: "Today" },
            { id: "2", title: "Ideas & Vision 💡", content: "• Boxy stacked sticky notes\n• macOS liquid frosted glass aesthetic\n• Real-time auto-saving", color: "#ffab91", date: "Today" },
            { id: "3", title: "Quick Checklist ✨", content: "1. Drag & reorder dock icons\n2. Toggle widgets in dock settings\n3. Enjoy your clean desk!", color: "#a5d6a7", date: "Yesterday" }
        ];
        if (typeof AtollServices !== "undefined" && AtollServices.Settings) {
            AtollServices.Settings.set("stickyNotes", defs);
            AtollServices.Settings.save();
        }
        return defs;
    }

    property var notesList: panel.loadNotes()

    Connections {
        target: (typeof AtollServices !== "undefined") ? AtollServices.Settings : null
        function onStickyNotesChanged() {
            var saved = AtollServices.Settings.stickyNotes;
            if (Array.isArray(saved)) {
                panel.notesList = JSON.parse(JSON.stringify(saved));
            }
        }
    }

    readonly property var palette: ["#ffe082", "#ffab91", "#a5d6a7", "#90caf9", "#ce93d8", "#3a3a3c"]

    function isDarkColor(colStr) {
        return colStr === "#3a3a3c" || colStr === "#2c2c2e" || colStr === "#1c1c1e";
    }

    function persistNotes(list) {
        if (typeof AtollServices !== "undefined" && AtollServices.Settings) {
            AtollServices.Settings.set("stickyNotes", list);
            AtollServices.Settings.save();
        }
    }

    function openNote(note) {
        panel.activeNote = JSON.parse(JSON.stringify(note));
        titleInput.text = panel.activeNote.title || "";
        contentInput.text = panel.activeNote.content || "";
        panel.viewMode = "detail";
    }

    function saveCurrentNote() {
        if (!panel.activeNote) return;
        var list = JSON.parse(JSON.stringify(panel.notesList));
        var found = false;
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === panel.activeNote.id) {
                list[i].title = panel.activeNote.title;
                list[i].content = panel.activeNote.content;
                list[i].color = panel.activeNote.color;
                list[i].date = Qt.formatDateTime(new Date(), "hh:mm");
                found = true;
                break;
            }
        }
        if (!found) {
            list.unshift(panel.activeNote);
        }
        panel.notesList = list;
        panel.persistNotes(list);
    }

    function createNote() {
        const newId = Date.now().toString();
        const colors = ["#ffe082", "#ffab91", "#a5d6a7", "#90caf9", "#ce93d8"];
        const chosenColor = colors[panel.notesList.length % colors.length];
        const newNote = {
            id: newId,
            title: "New Note",
            content: "",
            color: chosenColor,
            date: "Just now"
        };
        var updated = [newNote].concat(panel.notesList);
        panel.notesList = updated;
        panel.persistNotes(updated);
        panel.openNote(newNote);
        titleInput.forceActiveFocus();
        titleInput.selectAll();
    }

    function deleteNote(id) {
        var updated = panel.notesList.filter(function(n) { return n.id !== id; });
        panel.notesList = updated;
        panel.persistNotes(updated);
        panel.activeNote = null;
        panel.viewMode = "stack";
    }

    function setActiveColor(col) {
        if (!panel.activeNote) return;
        panel.activeNote.color = col;
        panel.saveCurrentNote();
    }

    readonly property real stackContentHeight: notesColumn.implicitHeight

    // ── TOP BAR / HEADER ──────────────────────────────────────────────────
    Item {
        id: headerBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 40

        // Stack Mode Header
        RowLayout {
            anchors.fill: parent
            visible: panel.viewMode === "stack"
            spacing: 8

            MaterialSymbol {
                text: "sticky_note_2"
                iconSize: 20
                color: "#ffe082"
            }

            StyledText {
                text: Translation.tr("Sticky Notes")
                font.pixelSize: 14
                font.weight: Font.DemiBold
                color: "#ffffff"
            }

            Rectangle {
                implicitWidth: countBadge.implicitWidth + 10
                implicitHeight: 18
                radius: 9
                color: Qt.rgba(1, 1, 1, 0.14)
                StyledText {
                    id: countBadge
                    anchors.centerIn: parent
                    text: String(panel.notesList.length)
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: "#ffffff"
                }
            }

            Item { Layout.fillWidth: true }

            // + New Note Button
            Rectangle {
                implicitWidth: addRow.implicitWidth + 14
                implicitHeight: 28
                radius: 14
                color: addHover.hovered ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.12)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.25)
                scale: addTap.pressed ? 0.96 : 1.0

                RowLayout {
                    id: addRow
                    anchors.centerIn: parent
                    spacing: 4
                    MaterialSymbol {
                        text: "add"
                        iconSize: 16
                        color: "#ffffff"
                    }
                    StyledText {
                        text: Translation.tr("New Note")
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: "#ffffff"
                    }
                }

                HoverHandler { id: addHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: addTap; onTapped: panel.createNote() }
            }
        }

        // Detail Mode Header
        RowLayout {
            anchors.fill: parent
            visible: panel.viewMode === "detail"
            spacing: 8

            // < Back to Stack Button
            Rectangle {
                implicitWidth: backRow.implicitWidth + 14
                implicitHeight: 28
                radius: 14
                color: backHover.hovered ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.12)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.25)
                scale: backTap.pressed ? 0.96 : 1.0

                RowLayout {
                    id: backRow
                    anchors.centerIn: parent
                    spacing: 2
                    MaterialSymbol {
                        text: "chevron_left"
                        iconSize: 18
                        color: "#ffffff"
                    }
                    StyledText {
                        text: Translation.tr("Stack")
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: "#ffffff"
                    }
                }

                HoverHandler { id: backHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    id: backTap
                    onTapped: {
                        panel.saveCurrentNote();
                        panel.viewMode = "stack";
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Color Swatches
            Row {
                spacing: 6
                Layout.alignment: Qt.AlignVCenter
                Repeater {
                    model: panel.palette
                    delegate: Rectangle {
                        required property string modelData
                        width: 18
                        height: 18
                        radius: 9
                        color: modelData
                        border.width: (panel.activeNote && panel.activeNote.color === modelData) ? 2 : 1
                        border.color: (panel.activeNote && panel.activeNote.color === modelData) ? "#ffffff" : Qt.rgba(1, 1, 1, 0.4)
                        scale: colorTap.pressed ? 0.9 : 1.0

                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            id: colorTap
                            onTapped: panel.setActiveColor(modelData)
                        }
                    }
                }
            }

            // Delete Note Button
            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 14
                color: delHover.hovered ? Qt.rgba(1, 0.2, 0.2, 0.35) : Qt.rgba(1, 1, 1, 0.12)
                border.width: 1
                border.color: delHover.hovered ? Qt.rgba(1, 0.3, 0.3, 0.5) : Qt.rgba(1, 1, 1, 0.2)
                scale: delTap.pressed ? 0.94 : 1.0

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "delete"
                    iconSize: 16
                    color: delHover.hovered ? "#ff6b6b" : "#e0e0e0"
                }

                HoverHandler { id: delHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    id: delTap
                    onTapped: {
                        if (panel.activeNote)
                            panel.deleteNote(panel.activeNote.id);
                    }
                }
            }
        }
    }

    // ── MAIN BODY ─────────────────────────────────────────────────────────
    Item {
        anchors.top: headerBar.bottom
        anchors.topMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        // ── 1. STACK MODE VIEW ─────────────────────────────────────────────
        StyledFlickable {
            id: stackFlickable
            anchors.fill: parent
            visible: panel.viewMode === "stack"
            contentHeight: notesColumn.implicitHeight
            clip: true

            Column {
                id: notesColumn
                width: stackFlickable.width
                spacing: 8

                Repeater {
                    model: panel.notesList
                    delegate: Rectangle {
                        id: noteCard
                        required property var modelData
                        required property int index
                        width: notesColumn.width
                        implicitHeight: Math.min(100, Math.max(68, cardCol.implicitHeight + 18))
                        radius: 12
                        color: modelData.color || "#ffe082"
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.35)

                        readonly property bool dark: panel.isDarkColor(modelData.color)
                        readonly property color textMain: dark ? "#ffffff" : "#1c1c1e"
                        readonly property color textSub: dark ? Qt.rgba(1, 1, 1, 0.7) : Qt.rgba(0.1, 0.1, 0.1, 0.65)

                        scale: cardHover.hovered ? 1.015 : 1.0
                        Behavior on scale {
                            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                        }

                        // Top sticky tape accent
                        Rectangle {
                            anchors.top: parent.top
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 36
                            height: 3
                            radius: 1.5
                            color: Qt.darker(parent.color, 1.25)
                            opacity: 0.6
                        }

                        ColumnLayout {
                            id: cardCol
                            anchors.fill: parent
                            anchors.margins: 10
                            anchors.topMargin: 8
                            spacing: 3

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                StyledText {
                                    Layout.fillWidth: true
                                    text: modelData.title || Translation.tr("Untitled Note")
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    color: noteCard.textMain
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    text: modelData.date || ""
                                    font.pixelSize: 10
                                    color: noteCard.textSub
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                text: modelData.content ? modelData.content.replace(/\\n/g, " ") : Translation.tr("(Empty note)")
                                font.pixelSize: 12
                                color: noteCard.textSub
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.Wrap
                            }
                        }

                        HoverHandler { id: cardHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: panel.openNote(modelData)
                        }
                    }
                }

                // Empty state if 0 notes
                Rectangle {
                    visible: panel.notesList.length === 0
                    width: parent.width
                    implicitHeight: 120
                    radius: 12
                    color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.15)

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        MaterialSymbol {
                            Layout.alignment: Qt.AlignHCenter
                            text: "edit_note"
                            iconSize: 32
                            color: Qt.rgba(1, 1, 1, 0.4)
                        }
                        StyledText {
                            Layout.alignment: Qt.AlignHCenter
                            text: Translation.tr("No sticky notes yet")
                            font.pixelSize: 13
                            color: Qt.rgba(1, 1, 1, 0.6)
                        }
                    }
                }
            }
        }

        // ── 2. DETAIL / EDIT MODE VIEW ─────────────────────────────────────
        Rectangle {
            id: detailContainer
            anchors.fill: parent
            visible: panel.viewMode === "detail"
            radius: 14
            color: (panel.activeNote && panel.activeNote.color) ? panel.activeNote.color : "#ffe082"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.40)

            readonly property bool dark: panel.isDarkColor(color)
            readonly property color textMain: dark ? "#ffffff" : "#1c1c1e"
            readonly property color textSub: dark ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(0.1, 0.1, 0.1, 0.6)

            // Top adhesive strip
            Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: 64
                height: 4
                radius: 2
                color: Qt.darker(parent.color, 1.25)
                opacity: 0.6
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                // Title Input
                TextInput {
                    id: titleInput
                    Layout.fillWidth: true
                    font.pixelSize: 15
                    font.weight: Font.Bold
                    color: detailContainer.textMain
                    selectByMouse: true
                    clip: true

                    onTextChanged: {
                        if (panel.activeNote && text !== panel.activeNote.title) {
                            panel.activeNote.title = text;
                            panel.saveCurrentNote();
                        }
                    }

                    Text {
                        anchors.fill: parent
                        visible: !titleInput.text && !titleInput.activeFocus
                        text: Translation.tr("Note Title...")
                        font.pixelSize: 15
                        font.weight: Font.Bold
                        color: detailContainer.textSub
                    }
                }

                // Subtle divider
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: detailContainer.dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.12)
                }

                // Content Multi-line Text Area
                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: contentInput.implicitHeight
                    clip: true

                    TextEdit {
                        id: contentInput
                        width: parent.width
                        font.pixelSize: 13
                        color: detailContainer.textMain
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true

                        onTextChanged: {
                            if (panel.activeNote && text !== panel.activeNote.content) {
                                panel.activeNote.content = text;
                                panel.saveCurrentNote();
                            }
                        }

                        Text {
                            anchors.fill: parent
                            visible: !contentInput.text && !contentInput.activeFocus
                            text: Translation.tr("Write note here...")
                            font.pixelSize: 13
                            color: detailContainer.textSub
                        }
                    }
                }

                // Bottom bar inside focused note: Done button
                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        text: panel.activeNote ? (panel.activeNote.date || "Auto-saved") : ""
                        font.pixelSize: 10
                        color: detailContainer.textSub
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: doneRow.implicitWidth + 16
                        implicitHeight: 26
                        radius: 13
                        color: detailContainer.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.15)
                        scale: doneTap.pressed ? 0.95 : 1.0

                        RowLayout {
                            id: doneRow
                            anchors.centerIn: parent
                            spacing: 4
                            MaterialSymbol {
                                text: "check"
                                iconSize: 14
                                color: detailContainer.textMain
                            }
                            StyledText {
                                text: Translation.tr("Done")
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: detailContainer.textMain
                            }
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            id: doneTap
                            onTapped: {
                                panel.saveCurrentNote();
                                panel.viewMode = "stack";
                            }
                        }
                    }
                }
            }
        }
    }
}
