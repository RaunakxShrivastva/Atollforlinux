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
 * Sticky Notes utility tile.
 * Shows boxy stacked post-it notes with a subtle spring fan-out on hover.
 * Clicking opens the liquid glass NotesPanel where notes can be flipped through,
 * focused, edited, or folded back into the stack.
 */
UtilityTile {
    id: tile

    readonly property var notes: (typeof AtollServices !== "undefined" && AtollServices.Settings && AtollServices.Settings.stickyNotes && AtollServices.Settings.stickyNotes.length > 0)
        ? AtollServices.Settings.stickyNotes
        : [
            { id: "1", title: "Welcome 📌", content: "Click to edit, click back to fold.", color: "#ffe082", date: "Today" },
            { id: "2", title: "Ideas 💡", content: "Stacked sticky notes for Atoll dock.", color: "#ffab91", date: "Today" },
            { id: "3", title: "Checklist ✨", content: "Glass design & fluid animations.", color: "#a5d6a7", date: "Yesterday" }
        ]

    readonly property var topNote: tile.notes.length > 0 ? tile.notes[0] : null
    readonly property int count: tile.notes.length

    surfaceColor: tile.hovered ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(1, 1, 1, 0.08)
    contentColor: "#ffffff"

    tooltipText: tile.topNote
        ? Translation.tr("Notes · %1 (%2)").arg(tile.topNote.title || "Note").arg(tile.count)
        : Translation.tr("Sticky Notes")
    panelSubtitle: Translation.tr("%1 %2").arg(tile.count).arg(tile.count === 1 ? Translation.tr("note") : Translation.tr("notes"))
    panelWidth: 360

    // ── The Stacked Notes Icon (Square face or Left of Wide) ───────────────
    Item {
        id: stackIcon
        width: tile.wide ? tile.badgeSize + tile.pad : tile.width
        height: tile.height

        Item {
            id: stackContainer
            anchors.centerIn: parent
            width: Math.round(tile.side * 0.58)
            height: Math.round(tile.side * 0.58)

            // Card 1: Bottom Note (Peach / Coral)
            Rectangle {
                id: cardBottom
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: tile.hovered ? -6 : -4
                anchors.verticalCenterOffset: tile.hovered ? -4 : -3
                width: parent.width * 0.90
                height: parent.height * 0.90
                radius: Math.max(4, Math.round(width * 0.15))
                color: (tile.notes.length > 2 && tile.notes[2].color) ? tile.notes[2].color : "#ffab91"
                rotation: tile.hovered ? -16 : -9
                transformOrigin: Item.Center
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.35)
                opacity: 0.92

                Behavior on rotation {
                    NumberAnimation { duration: 250; easing.type: Easing.OutBack }
                }
                Behavior on anchors.horizontalCenterOffset {
                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                }
            }

            // Card 2: Middle Note (Mint Green)
            Rectangle {
                id: cardMiddle
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: tile.hovered ? 6 : 4
                anchors.verticalCenterOffset: tile.hovered ? -3 : -2
                width: parent.width * 0.92
                height: parent.height * 0.92
                radius: Math.max(4, Math.round(width * 0.15))
                color: (tile.notes.length > 1 && tile.notes[1].color) ? tile.notes[1].color : "#a5d6a7"
                rotation: tile.hovered ? 14 : 7
                transformOrigin: Item.Center
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.40)
                opacity: 0.96

                Behavior on rotation {
                    NumberAnimation { duration: 250; easing.type: Easing.OutBack }
                }
                Behavior on anchors.horizontalCenterOffset {
                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                }
            }

            // Card 3: Top Front Note (Canary Yellow)
            Rectangle {
                id: cardTop
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 2
                width: parent.width * 0.92
                height: parent.height * 0.92
                radius: Math.max(4, Math.round(width * 0.14))
                color: (tile.topNote && tile.topNote.color) ? tile.topNote.color : "#ffe082"
                rotation: 0
                transformOrigin: Item.Center
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.45)

                scale: tile.hovered ? 1.05 : 1.0
                Behavior on scale {
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }

                // Top tape/strip
                Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width * 0.45
                    height: Math.max(2, Math.round(parent.height * 0.08))
                    radius: 2
                    color: Qt.darker(cardTop.color, 1.25)
                    opacity: 0.6
                }

                // Mini preview lines on the top sticky note
                Column {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 2
                    spacing: Math.max(2, Math.round(cardTop.height * 0.08))
                    width: parent.width * 0.65

                    Rectangle {
                        width: parent.width * 0.60
                        height: Math.max(1.5, Math.round(cardTop.height * 0.06))
                        radius: 1
                        color: Qt.rgba(0.2, 0.15, 0.1, 0.55)
                    }
                    Rectangle {
                        width: parent.width * 0.90
                        height: Math.max(1.5, Math.round(cardTop.height * 0.06))
                        radius: 1
                        color: Qt.rgba(0.2, 0.15, 0.1, 0.45)
                    }
                    Rectangle {
                        width: parent.width * 0.45
                        height: Math.max(1.5, Math.round(cardTop.height * 0.06))
                        radius: 1
                        color: Qt.rgba(0.2, 0.15, 0.1, 0.40)
                    }
                }
            }
        }
    }

    // ── Wide Face: Top Note Preview & Count ─────────────────────────────────
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: stackIcon.width
        anchors.rightMargin: tile.pad * 2
        anchors.topMargin: tile.pad
        anchors.bottomMargin: tile.pad
        visible: tile.wide
        spacing: tile.pad

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 0

            TileText {
                Layout.fillWidth: true
                text: tile.topNote ? tile.topNote.title : Translation.tr("Sticky Notes")
                color: tile.contentColor
                font.family: Appearance.font.family.title
                font.variableAxes: Appearance.font.variableAxes.titleRounded
                font.pixelSize: Math.round(tile.height * 0.28)
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            TileCaption {
                Layout.fillWidth: true
                text: tile.topNote ? (tile.topNote.content ? tile.topNote.content.replace(/\n/g, " ") : "") : Translation.tr("Click to add note")
                color: tile.captionColor
                font.pixelSize: tile.captionSize
                elide: Text.ElideRight
            }
        }

        // Count Pill
        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: countText.implicitWidth + 12
            implicitHeight: 22
            radius: 11
            color: Qt.rgba(1, 1, 1, 0.14)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.18)

            StyledText {
                id: countText
                anchors.centerIn: parent
                text: String(tile.count)
                color: "#ffffff"
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }
    }
}
