import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../theme"
import "../services"

Item {
    id: root

    readonly property bool wantsKeyboard: inputField.activeFocus
    property bool modelPickerOpen: false

    function focusInput() {
        inputField.forceActiveFocus();
    }

    function submitCurrent() {
        var txt = inputField.text.trim();
        if (txt === "" || AiChatService.isStreaming) return;
        inputField.text = "";
        AiChatService.sendMessage(txt);
        Qt.callLater(scrollToBottom);
    }

    function scrollToBottom() {
        if (chatList.count > 0) {
            chatList.positionViewAtEnd();
        }
    }

    onVisibleChanged: {
        if (visible) {
            Qt.callLater(focusInput);
            Qt.callLater(scrollToBottom);
        } else {
            modelPickerOpen = false;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.topMargin: 6
        anchors.bottomMargin: 10
        spacing: 8

        // ── Top Bar: Model Pill + Clear ─────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // Model Selector Pill
            Rectangle {
                id: modelPill
                implicitHeight: 24
                implicitWidth: modelPillRow.implicitWidth + 16
                radius: 12
                color: modelMouse.containsMouse || root.modelPickerOpen
                    ? Qt.rgba(1, 1, 1, 0.13)
                    : Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: root.modelPickerOpen
                    ? Qt.rgba(1, 1, 1, 0.28)
                    : Qt.rgba(1, 1, 1, 0.11)

                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                Row {
                    id: modelPillRow
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6
                        height: 6
                        radius: 3
                        color: AiChatService.selectedModel.indexOf("gemini:") === 0 ? "#60a5fa" : "#34d399"
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: AiChatService.currentModelLabel
                        color: Qt.rgba(1, 1, 1, 0.88)
                        font.family: Typography.family
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.modelPickerOpen ? "▴" : "▾"
                        color: Qt.rgba(1, 1, 1, 0.5)
                        font.pixelSize: 9
                    }
                }

                MouseArea {
                    id: modelMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.modelPickerOpen = !root.modelPickerOpen
                }
            }

            // Streaming indicator
            Row {
                spacing: 5
                opacity: AiChatService.isStreaming ? 1.0 : 0.0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: 150 } }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 5
                    height: 5
                    radius: 2.5
                    color: "#34d399"
                    SequentialAnimation on opacity {
                        running: AiChatService.isStreaming
                        loops: Animation.Infinite
                        NumberAnimation { from: 1.0; to: 0.25; duration: 450; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 0.25; to: 1.0; duration: 450; easing.type: Easing.InOutSine }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Streaming"
                    color: Qt.rgba(1, 1, 1, 0.5)
                    font.family: Typography.family
                    font.pixelSize: 10
                }
            }

            Item { Layout.fillWidth: true }

            // Clear Conversation Pill
            Rectangle {
                implicitHeight: 24
                implicitWidth: clearLabel.implicitWidth + 16
                radius: 12
                opacity: AiChatService.messages.count > 0 ? 1.0 : 0.0
                visible: opacity > 0.01
                color: clearMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.10)

                Behavior on opacity { NumberAnimation { duration: 150 } }
                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    id: clearLabel
                    anchors.centerIn: parent
                    text: "Clear"
                    color: Qt.rgba(1, 1, 1, 0.65)
                    font.family: Typography.family
                    font.pixelSize: 10
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        AiChatService.clearChat();
                        root.focusInput();
                    }
                }
            }
        }

        // ── Inline Collapsible Model Strip ──────────────────────────────────
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.modelPickerOpen ? 28 : 0
            clip: true
            opacity: root.modelPickerOpen ? 1.0 : 0.0

            Behavior on Layout.preferredHeight {
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: 150 }
            }

            Row {
                spacing: 6
                anchors.verticalCenter: parent.verticalCenter

                Repeater {
                    model: AiChatService.availableModels
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: AiChatService.selectedModel === modelData.id

                        height: 24
                        width: itemLbl.implicitWidth + 16
                        radius: 12
                        color: active ? Qt.rgba(1, 1, 1, 0.18) : (mItemMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.04))
                        border.width: 1
                        border.color: active ? Qt.rgba(1, 1, 1, 0.34) : Qt.rgba(1, 1, 1, 0.09)

                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            id: itemLbl
                            anchors.centerIn: parent
                            text: modelData.label
                            color: active ? "#ffffff" : Qt.rgba(1, 1, 1, 0.68)
                            font.family: Typography.family
                            font.pixelSize: 10
                            font.weight: active ? Font.DemiBold : Font.Normal
                        }

                        MouseArea {
                            id: mItemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                AiChatService.selectedModel = modelData.id;
                                root.modelPickerOpen = false;
                                root.focusInput();
                            }
                        }
                    }
                }
            }
        }

        // ── Chat Messages / Empty State ─────────────────────────────────────
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Minimal Empty State
            Text {
                anchors.centerIn: parent
                visible: AiChatService.messages.count === 0
                opacity: visible ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 180 } }
                text: "Ask anything"
                color: Qt.rgba(1, 1, 1, 0.42)
                font.family: Typography.familyDisplay
                font.pixelSize: 15
                font.weight: Font.Medium
            }

            ListView {
                id: chatList
                anchors.fill: parent
                clip: true
                spacing: 8
                boundsBehavior: Flickable.StopAtBounds
                model: AiChatService.messages
                visible: count > 0

                onCountChanged: Qt.callLater(root.scrollToBottom)

                Connections {
                    target: AiChatService
                    function on_StreamBufferChanged() {
                        if (chatList.atYEnd || AiChatService.isStreaming) {
                            Qt.callLater(root.scrollToBottom);
                        }
                    }
                }

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    width: 4
                }

                delegate: Item {
                    id: msgDelegate
                    required property int msgId
                    required property string role
                    required property string text
                    required property string model
                    required property bool streaming
                    required property bool isError
                    required property int index

                    readonly property bool isUser: role === "user"
                    property bool copied: false
                    readonly property real footerMinWidth: !isUser ? 120 : 0
                    readonly property real naturalContentWidth: Math.max(textMeasureProbe.implicitWidth, footerMinWidth)

                    width: chatList.width
                    height: bubbleRect.height

                    // Unconstrained probe to measure natural unwrapped text width without circular binding
                    TextEdit {
                        id: textMeasureProbe
                        visible: false
                        text: msgDelegate.text
                        wrapMode: TextEdit.NoWrap
                        font.family: Typography.family
                        font.pixelSize: 12
                    }

                    // Smooth entrance animation (runs once on append)
                    property real enterProgress: 0
                    Component.onCompleted: enterAnim.start()
                    NumberAnimation {
                        id: enterAnim
                        target: msgDelegate
                        property: "enterProgress"
                        from: 0
                        to: 1
                        duration: 190
                        easing.type: Easing.OutCubic
                    }
                    opacity: enterProgress
                    transform: Translate { y: (1 - msgDelegate.enterProgress) * 8 }

                    Timer {
                        id: copiedTimer
                        interval: 1200
                        onTriggered: msgDelegate.copied = false
                    }

                    Rectangle {
                        id: bubbleRect
                        anchors.right: msgDelegate.isUser ? parent.right : undefined
                        anchors.left: msgDelegate.isUser ? undefined : parent.left
                        width: msgDelegate.isUser
                            ? Math.min(parent.width * 0.78, Math.max(44, textMeasureProbe.implicitWidth + 24))
                            : (!msgDelegate.text && msgDelegate.streaming
                                ? 52
                                : Math.min(parent.width * 0.92, Math.max(108, msgDelegate.naturalContentWidth + 24)))
                        height: msgCol.implicitHeight + 16
                        radius: 13
                        color: msgDelegate.isError
                            ? Qt.rgba(1.0, 0.27, 0.23, 0.14)
                            : (msgDelegate.isUser ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(1, 1, 1, 0.045))
                        border.width: 1
                        border.color: msgDelegate.isError
                            ? Qt.rgba(1.0, 0.27, 0.23, 0.35)
                            : (msgDelegate.isUser ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.09))

                        HoverHandler { id: bubbleHover }

                        Column {
                            id: msgCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 12
                            anchors.topMargin: 8
                            spacing: 4

                            // 3-dot breathing loader before first token arrives
                            Row {
                                spacing: 4
                                visible: !msgDelegate.isUser && msgDelegate.streaming && msgDelegate.text === ""
                                padding: 2

                                Repeater {
                                    model: 3
                                    delegate: Rectangle {
                                        required property int index
                                        width: 5
                                        height: 5
                                        radius: 2.5
                                        color: Qt.rgba(1, 1, 1, 0.65)
                                        SequentialAnimation on opacity {
                                            running: msgDelegate.streaming && msgDelegate.text === ""
                                            loops: Animation.Infinite
                                            PauseAnimation { duration: index * 140 }
                                            NumberAnimation { from: 0.25; to: 1.0; duration: 360; easing.type: Easing.InOutSine }
                                            NumberAnimation { from: 1.0; to: 0.25; duration: 360; easing.type: Easing.InOutSine }
                                            PauseAnimation { duration: Math.max(0, (2 - index) * 140) }
                                        }
                                    }
                                }
                            }

                            TextEdit {
                                id: msgEdit
                                width: parent.width
                                visible: msgDelegate.text !== ""
                                text: msgDelegate.text
                                readOnly: true
                                selectByMouse: true
                                wrapMode: TextEdit.Wrap
                                color: msgDelegate.isError ? "#ff6961" : (msgDelegate.isUser ? "#ffffff" : Qt.rgba(1, 1, 1, 0.90))
                                selectionColor: Qt.rgba(1, 1, 1, 0.24)
                                selectedTextColor: "#ffffff"
                                font.family: Typography.family
                                font.pixelSize: 12
                            }

                            // Subtle footer for assistant messages (model + copy)
                            RowLayout {
                                width: parent.width
                                visible: !msgDelegate.isUser && !msgDelegate.streaming && msgDelegate.text !== ""
                                spacing: 8

                                Text {
                                    id: modelLabel
                                    text: msgDelegate.model
                                    color: Qt.rgba(1, 1, 1, 0.35)
                                    font.family: Typography.family
                                    font.pixelSize: 9
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    id: copyLabel
                                    text: msgDelegate.copied ? "Copied" : "Copy"
                                    color: msgDelegate.copied ? "#34d399" : Qt.rgba(1, 1, 1, bubbleHover.hovered ? 0.72 : 0.35)
                                    font.family: Typography.family
                                    font.pixelSize: 9
                                    font.weight: Font.Medium

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            AiChatService.copyText(msgDelegate.text);
                                            msgDelegate.copied = true;
                                            copiedTimer.restart();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Bottom Composer Bar: [+] [ Ask anything... -> ] [⌘] ─────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // Left circular "+" button (new chat)
            Rectangle {
                Layout.alignment: Qt.AlignBottom
                width: 36
                height: 36
                radius: 18
                color: plusMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.14)
                scale: plusMouse.pressed ? 0.92 : (plusMouse.containsMouse ? 1.04 : 1.0)

                Behavior on color { ColorAnimation { duration: 120 } }
                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    color: Qt.rgba(1, 1, 1, 0.78)
                    font.family: Typography.family
                    font.pixelSize: 15
                    font.weight: Font.Normal
                }

                MouseArea {
                    id: plusMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        AiChatService.clearChat();
                        root.focusInput();
                    }
                }
            }

            // Center pill input ("Ask anything..." + blue right arrow)
            Rectangle {
                id: composerBox
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(76, Math.max(36, inputField.contentHeight + 16))
                radius: 18
                color: Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: inputField.activeFocus ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(1, 1, 1, 0.14)

                Behavior on border.color { ColorAnimation { duration: 140 } }
                Behavior on Layout.preferredHeight { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 15
                    anchors.rightMargin: 10
                    anchors.topMargin: 5
                    anchors.bottomMargin: 5
                    spacing: 8

                    Flickable {
                        id: inputFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: Math.max(height, inputField.contentHeight)
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        TextEdit {
                            id: inputField
                            width: inputFlick.width
                            height: Math.max(inputFlick.height, contentHeight)
                            verticalAlignment: lineCount <= 1 ? TextEdit.AlignVCenter : TextEdit.AlignTop
                            color: "#ffffff"
                            selectionColor: Qt.rgba(1, 1, 1, 0.25)
                            selectedTextColor: "#ffffff"
                            font.family: Typography.family
                            font.pixelSize: 12
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true

                            Text {
                                anchors.fill: parent
                                text: "Ask anything..."
                                color: Qt.rgba(1, 1, 1, 0.38)
                                font: parent.font
                                visible: parent.text === ""
                                verticalAlignment: Text.AlignVCenter
                            }

                            Keys.onPressed: event => {
                                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                    && !(event.modifiers & Qt.ShiftModifier)) {
                                    event.accepted = true;
                                    root.submitCurrent();
                                }
                            }
                        }
                    }

                    // Minimal inline blue arrow (or stop square while streaming)
                    Item {
                        id: sendBtn
                        Layout.alignment: inputField.lineCount <= 1 ? Qt.AlignVCenter : Qt.AlignBottom
                        Layout.bottomMargin: inputField.lineCount <= 1 ? 0 : 1
                        width: 24
                        height: 24
                        readonly property bool canSend: inputField.text.trim() !== ""
                        scale: sendMouse.pressed ? 0.88 : (sendMouse.containsMouse ? 1.12 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: AiChatService.isStreaming ? "■" : "→"
                            font.pixelSize: AiChatService.isStreaming ? 10 : 15
                            font.bold: true
                            color: AiChatService.isStreaming
                                ? "#ff6961"
                                : (sendBtn.canSend ? "#3b82f6" : Qt.rgba(0.23, 0.51, 0.96, 0.72))
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }

                        MouseArea {
                            id: sendMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: (AiChatService.isStreaming || sendBtn.canSend) ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (AiChatService.isStreaming) {
                                    AiChatService.stopStreaming();
                                } else {
                                    root.submitCurrent();
                                }
                            }
                        }
                    }
                }
            }

            // Right circular "⌘" button (toggle model picker)
            Rectangle {
                Layout.alignment: Qt.AlignBottom
                width: 36
                height: 36
                radius: 18
                color: (cmdMouse.containsMouse || root.modelPickerOpen) ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: root.modelPickerOpen ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.14)
                scale: cmdMouse.pressed ? 0.92 : (cmdMouse.containsMouse ? 1.04 : 1.0)

                Behavior on color { ColorAnimation { duration: 120 } }
                Behavior on border.color { ColorAnimation { duration: 120 } }
                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: "⌘"
                    color: root.modelPickerOpen ? "#ffffff" : Qt.rgba(1, 1, 1, 0.78)
                    font.family: Typography.family
                    font.pixelSize: 13
                }

                MouseArea {
                    id: cmdMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.modelPickerOpen = !root.modelPickerOpen
                }
            }
        }
    }
}
