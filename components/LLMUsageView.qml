import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../theme"
import "../modules/dock/ii" as IiDock

/**
 * Beautiful, fully-functional AI Plan & Quota Usage section for Atoll Notch.
 * Powered by IiDock.AiPlanUsage (live Python backend for Antigravity, Claude, ChatGPT, OpenRouter).
 */
Item {
    id: root

    property var service: null
    property var providers: []
    property bool featureEnabled: true

    // Selected filter: "all" or specific targetId (e.g. "antigravity:gemini", "antigravity:other", "openrouter", "claude")
    property string selectedFilter: "all"

    // Retain service while visible so it polls and stays fresh
    Component.onCompleted: {
        if (visible) IiDock.AiPlanUsage.retain();
    }
    Component.onDestruction: {
        IiDock.AiPlanUsage.release();
    }
    onVisibleChanged: {
        if (visible) {
            IiDock.AiPlanUsage.retain();
            IiDock.AiPlanUsage.ensureFresh();
        } else {
            IiDock.AiPlanUsage.release();
        }
    }

    // Helper functions for provider colors
    function getProviderColor(item) {
        var pid = String(item?.providerId ?? "");
        var gid = String(item?.groupId ?? "");
        if (pid === "antigravity") {
            if (gid === "gemini") return "#4285f4";
            if (gid === "other") return "#ea580c";
            return "#0a84ff";
        }
        if (pid === "claude") return "#ea580c";
        if (pid === "chatgpt") return "#10b981";
        if (pid === "openrouter") return "#8b5cf6";
        if (pid === "opencode") return "#3b82f6";
        if (pid === "zai") return "#f59e0b";
        if (pid === "kimi") return "#ec4899";
        return "#0a84ff";
    }

    function getProviderIcon(item) {
        var pid = String(item?.providerId ?? "");
        var gid = String(item?.groupId ?? "");
        if (pid === "antigravity") {
            if (gid === "gemini") return "✦";
            if (gid === "other") return "⚡";
            return "▲";
        }
        if (pid === "claude") return "✳";
        if (pid === "chatgpt") return "❂";
        if (pid === "openrouter") return "❖";
        return "◆";
    }

    // Filter items based on selectedFilter
    readonly property var filteredItems: {
        var all = Array.from(IiDock.AiPlanUsage.items ?? []);
        if (root.selectedFilter === "all") return all;
        return all.filter(function(it) {
            var targetId = String(it.providerId ?? "");
            if (it.groupId) targetId += ":" + it.groupId;
            return targetId === root.selectedFilter || String(it.providerId) === root.selectedFilter;
        });
    }

    // Selected provider object (for status/errors)
    readonly property var currentSelectedProvider: {
        if (root.selectedFilter === "all") return null;
        var pList = IiDock.AiPlanUsage.displayProviders ?? [];
        for (var i = 0; i < pList.length; i++) {
            if (String(pList[i].targetId ?? pList[i].id) === root.selectedFilter) return pList[i];
        }
        return null;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        // ═════════════════════════════════════════════════════════════════════
        // TOP HEADER: Filter Chips & Refresh Action
        // ═════════════════════════════════════════════════════════════════════
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // Horizontal Filter Chips
            Flickable {
                Layout.fillWidth: true
                implicitHeight: 28
                contentWidth: filterChipsRow.implicitWidth
                contentHeight: 28
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Row {
                    id: filterChipsRow
                    spacing: 6

                    // "All" Chip
                    Rectangle {
                        height: 26
                        width: allLabel.implicitWidth + 20
                        radius: 13
                        color: root.selectedFilter === "all" ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: root.selectedFilter === "all" ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(1, 1, 1, 0.10)

                        Text {
                            id: allLabel
                            anchors.centerIn: parent
                            text: "All Models"
                            color: root.selectedFilter === "all" ? "#ffffff" : Qt.rgba(1, 1, 1, 0.65)
                            font.family: Typography.family
                            font.pixelSize: 11
                            font.weight: root.selectedFilter === "all" ? Font.DemiBold : Font.Normal
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectedFilter = "all"
                        }
                    }

                    // Dynamic Provider Chips
                    Repeater {
                        model: IiDock.AiPlanUsage.displayProviders ?? []

                        delegate: Rectangle {
                            id: provChip
                            required property var modelData
                            readonly property string chipTargetId: String(provChip.modelData.targetId ?? provChip.modelData.id ?? "")
                            readonly property bool isChosen: root.selectedFilter === chipTargetId
                            readonly property bool isAvail: provChip.modelData.available === true

                            height: 26
                            width: chipContentRow.implicitWidth + 18
                            radius: 13
                            color: isChosen ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(1, 1, 1, 0.05)
                            border.width: 1
                            border.color: isChosen ? Qt.rgba(1, 1, 1, 0.38) : Qt.rgba(1, 1, 1, 0.10)
                            opacity: isAvail ? 1.0 : 0.55

                            Row {
                                id: chipContentRow
                                anchors.centerIn: parent
                                spacing: 5

                                // Status Dot
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: isAvail ? (provChip.modelData.groupId === "gemini" ? "#4285f4" : (provChip.modelData.groupId === "other" ? "#ea580c" : "#10b981")) : Qt.rgba(1, 1, 1, 0.3)
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String(provChip.modelData.name ?? provChip.chipTargetId)
                                    color: isChosen ? "#ffffff" : Qt.rgba(1, 1, 1, 0.70)
                                    font.family: Typography.family
                                    font.pixelSize: 11
                                    font.weight: isChosen ? Font.DemiBold : Font.Normal
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedFilter = provChip.chipTargetId
                            }
                        }
                    }
                }
            }

            // Live Refresh Capsule
            Rectangle {
                implicitHeight: 26
                implicitWidth: refreshRow.implicitWidth + 18
                radius: 13
                color: refreshArea.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(1, 1, 1, 0.07)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.14)

                Row {
                    id: refreshRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "↻"
                        font.pixelSize: 13
                        font.bold: true
                        color: IiDock.AiPlanUsage.refreshing ? "#0a84ff" : Qt.rgba(1, 1, 1, 0.8)
                        rotation: IiDock.AiPlanUsage.refreshing ? 180 : 0
                        Behavior on rotation {
                            NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: IiDock.AiPlanUsage.refreshing ? "Updating…" : "Sync"
                        font.family: Typography.family
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: Qt.rgba(1, 1, 1, 0.85)
                    }
                }

                MouseArea {
                    id: refreshArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: !IiDock.AiPlanUsage.refreshing
                    onClicked: IiDock.AiPlanUsage.refresh(true)
                }
            }
        }

        // ═════════════════════════════════════════════════════════════════════
        // MAIN QUOTA CARDS
        // ═════════════════════════════════════════════════════════════════════
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Cards Scrollable Container
            Flickable {
                id: cardsFlickable
                anchors.fill: parent
                contentWidth: cardsRow.implicitWidth
                contentHeight: height
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                clip: true
                visible: root.filteredItems.length > 0

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: wheel => {
                        cardsFlickable.contentX = Math.max(0, Math.min(cardsFlickable.contentWidth - cardsFlickable.width, cardsFlickable.contentX - wheel.angleDelta.y * 1.5));
                    }
                }

                Row {
                    id: cardsRow
                    spacing: 8
                    height: parent.height

                    Repeater {
                        model: root.filteredItems

                        delegate: Rectangle {
                            id: quotaCard
                            required property var modelData
                            required property int index

                            readonly property bool isCredits: quotaCard.modelData.metricKind === "credits"
                            readonly property real usedPct: Math.max(0, Math.min(100, Number(quotaCard.modelData.usedPercent) || 0))
                            readonly property real remPct: Math.max(0, Math.min(100, Number(quotaCard.modelData.remainingPercent) || (100 - usedPct)))
                            readonly property string themeCol: root.getProviderColor(quotaCard.modelData)
                            readonly property bool isWarning: usedPct >= 80
                            readonly property bool isCritical: usedPct >= 95

                            readonly property int totalVisibleCards: Math.max(1, root.filteredItems.length)
                            // Auto-fit perfectly when <= 3 cards so zero pixels are chopped off
                            width: totalVisibleCards <= 3
                                ? Math.floor((cardsFlickable.width - (totalVisibleCards - 1) * cardsRow.spacing) / totalVisibleCards)
                                : Math.max(215, Math.floor((cardsFlickable.width - 2 * cardsRow.spacing) / 3))
                            height: cardsFlickable.height
                            radius: 14
                            color: Qt.rgba(1, 1, 1, 0.05)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.12)

                            // Subtle Top Glow Line
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.margins: 1
                                height: 2
                                radius: 1
                                opacity: 0.85
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 0.2; color: quotaCard.themeCol }
                                    GradientStop { position: 0.8; color: quotaCard.themeCol }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 4

                                // 1. Card Header: Model Badge & Window
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    // Symbol Icon Circle
                                    Rectangle {
                                        width: 22
                                        height: 22
                                        radius: 11
                                        color: Qt.rgba(1, 1, 1, 0.10)
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.16)

                                        Text {
                                            anchors.centerIn: parent
                                            text: root.getProviderIcon(quotaCard.modelData)
                                            font.pixelSize: 11
                                            color: quotaCard.themeCol
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: -1

                                        Text {
                                            Layout.fillWidth: true
                                            text: {
                                                var gName = String(quotaCard.modelData.groupName ?? "");
                                                if (gName.length > 0) return gName;
                                                return String(quotaCard.modelData.providerName ?? "AI Model");
                                            }
                                            color: "#ffffff"
                                            font.family: Typography.family
                                            font.pixelSize: 11
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: String(quotaCard.modelData.providerName ?? "")
                                            color: Qt.rgba(1, 1, 1, 0.50)
                                            font.family: Typography.family
                                            font.pixelSize: 9
                                            elide: Text.ElideRight
                                        }
                                    }

                                    // Window Pill
                                    Rectangle {
                                        implicitHeight: 18
                                        implicitWidth: windowText.implicitWidth + 12
                                        radius: 9
                                        color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.12)

                                        Text {
                                            id: windowText
                                            anchors.centerIn: parent
                                            text: String(quotaCard.modelData.windowLabel ?? "Limit")
                                            color: Qt.rgba(1, 1, 1, 0.75)
                                            font.family: Typography.family
                                            font.pixelSize: 9
                                            font.bold: true
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                // 2. Main Stat Display
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            text: quotaCard.isCredits 
                                                ? IiDock.AiPlanUsage.creditAmountText(quotaCard.modelData, false)
                                                : Math.round(quotaCard.usedPct) + "%"
                                            color: quotaCard.isCritical ? "#ff453a" : (quotaCard.isWarning ? "#ff9f0a" : "#ffffff")
                                            font.family: Typography.familyRounded
                                            font.pixelSize: 22
                                            font.bold: true
                                        }

                                        Text {
                                            text: quotaCard.isCredits 
                                                ? "Available balance" 
                                                : Math.round(quotaCard.remPct) + "% remaining"
                                            color: Qt.rgba(1, 1, 1, 0.60)
                                            font.family: Typography.family
                                            font.pixelSize: 10
                                        }
                                    }

                                    // Reset Pill Tag (if has reset)
                                    Rectangle {
                                        visible: !quotaCard.isCredits && Number(quotaCard.modelData.resetsAt) > 0
                                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                        implicitHeight: 22
                                        implicitWidth: resetRow.implicitWidth + 12
                                        radius: 6
                                        color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.14)

                                        Row {
                                            id: resetRow
                                            anchors.centerIn: parent
                                            spacing: 4

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "⏱"
                                                font.pixelSize: 9
                                                color: Qt.rgba(1, 1, 1, 0.6)
                                            }

                                            Text {
                                                id: resetText
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: IiDock.AiPlanUsage.formatReset(quotaCard.modelData.resetsAt)
                                                color: Qt.rgba(1, 1, 1, 0.75)
                                                font.family: Typography.family
                                                font.pixelSize: 9
                                                font.weight: Font.Medium
                                            }
                                        }
                                    }
                                }

                                // 3. Progress Bar (For Quotas)
                                Rectangle {
                                    Layout.fillWidth: true
                                    visible: !quotaCard.isCredits
                                    implicitHeight: 6
                                    radius: 3
                                    color: Qt.rgba(1, 1, 1, 0.10)

                                    Rectangle {
                                        height: parent.height
                                        width: Math.max(height, parent.width * quotaCard.usedPct / 100)
                                        radius: 3
                                        color: quotaCard.isCritical ? "#ff453a" : (quotaCard.isWarning ? "#ff9f0a" : quotaCard.themeCol)

                                        Behavior on width {
                                            NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                                        }
                                    }
                                }

                                // Status / Details Row
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    visible: !quotaCard.isCredits

                                    Text {
                                        text: quotaCard.usedPct === 0 ? "Full Quota Available" : (Math.round(quotaCard.usedPct) + "% consumed")
                                        color: Qt.rgba(1, 1, 1, 0.45)
                                        font.family: Typography.family
                                        font.pixelSize: 9
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: "Active"
                                        color: "#30d158"
                                        font.family: Typography.family
                                        font.pixelSize: 9
                                        font.bold: true
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Empty / Sign-in Needed State
            Rectangle {
                anchors.fill: parent
                visible: root.filteredItems.length === 0
                radius: 14
                color: Qt.rgba(1, 1, 1, 0.05)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.12)

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8
                    width: Math.min(parent.width - 40, 420)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: (root.currentSelectedProvider?.needsSignIn === true) ? "🔐" : "🤖"
                        font.pixelSize: 28
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: {
                            if (root.currentSelectedProvider) {
                                return String(root.currentSelectedProvider.error ?? "") || (root.currentSelectedProvider.name + " is not connected yet.");
                            }
                            return IiDock.AiPlanUsage.errorMessage || "No AI usage quotas detected. Connect Antigravity, Claude Code, or OpenRouter.";
                        }
                        color: Qt.rgba(1, 1, 1, 0.85)
                        font.family: Typography.family
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        wrapMode: Text.WordWrap
                    }

                    // Sign-in Action Button (e.g. for Claude Code)
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        visible: root.currentSelectedProvider?.needsSignIn === true
                        implicitHeight: 28
                        implicitWidth: signinRow.implicitWidth + 24
                        radius: 14
                        color: "#0a84ff"

                        Row {
                            id: signinRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: IiDock.AiPlanUsage.claudeSignInPending ? "⏳" : "➔"
                                font.pixelSize: 11
                                color: "#ffffff"
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: IiDock.AiPlanUsage.claudeSignInPending ? "Waiting for Terminal…" : "Refresh Sign-in"
                                font.family: Typography.family
                                font.pixelSize: 11
                                font.bold: true
                                color: "#ffffff"
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: IiDock.AiPlanUsage.refreshClaudeSignIn()
                        }
                    }
                }
            }
        }
    }
}
