import QtQuick
import "kde_widgets/timer" as KDETimer

CardWidget {
    id: root

    content: Component {
        Item {
            id: body
            anchors.fill: parent
            anchors.leftMargin: -16
            anchors.rightMargin: -16
            anchors.topMargin: -14
            anchors.bottomMargin: -14

            FontLoader { id: sfRegular; source: Qt.resolvedUrl("kde_assets/fonts/sf_pro_display_regular.otf") }

            readonly property string sfName: sfRegular.status === FontLoader.Ready ? sfRegular.name : root.fam
            readonly property color fg: (parent && parent.ctx) ? parent.ctx.fg : "#ffffff"
            readonly property bool isWide: width >= height * 1.65
            readonly property real wideGap: Math.round(height * 0.04)
            readonly property real _minSide: Math.min(width, height)
            readonly property real _btnSize: _minSide * 0.22

            // 0 = IDLE, 1 = RUNNING, 2 = PAUSED, 3 = FINISHED
            property int timerState: 0
            property int selectedMinutes: 1
            property int selectedSeconds: 0
            property real remainingMs: 0
            property real targetTime: 0
            readonly property int displayMinutes: Math.floor(remainingMs / 60000)
            readonly property int displaySeconds: Math.floor((remainingMs % 60000) / 1000)

            function startTimer() {
                var ms = (selectedMinutes * 60 + selectedSeconds) * 1000;
                if (ms <= 0) return;
                remainingMs = ms;
                targetTime = Date.now() + ms;
                timerState = 1;
            }
            function pauseTimer() {
                remainingMs = Math.max(0, targetTime - Date.now());
                timerState = 2;
            }
            function resumeTimer() {
                targetTime = Date.now() + remainingMs;
                timerState = 1;
            }
            function cancelTimer() {
                timerState = 0;
                remainingMs = 0;
            }

            Timer {
                interval: 100
                repeat: true
                running: body.timerState === 1
                onTriggered: {
                    body.remainingMs = Math.max(0, body.targetTime - Date.now());
                    if (body.remainingMs === 0) body.timerState = 3;
                }
            }

            ListModel {
                id: presetsModel
                ListElement { label: "1 min";  mins: 1;  secs: 0; pillColor: "#4ECDC4" }
                ListElement { label: "2 min";  mins: 2;  secs: 0; pillColor: "#45B7D1" }
                ListElement { label: "3 min";  mins: 3;  secs: 0; pillColor: "#96CEB4" }
                ListElement { label: "5 min";  mins: 5;  secs: 0; pillColor: "#FF6B6B" }
            }

            // Left panel: Presets (wide mode)
            Item {
                id: leftPanel
                visible: body.isWide
                clip: true
                anchors { top: parent.top; left: parent.left; bottom: parent.bottom; right: rightPanel.left; rightMargin: body.wideGap }
                readonly property real _margin: Math.round(body.height * 0.09)
                readonly property real _cardSize: Math.max(10, Math.round(body.height * 0.058))
                readonly property real _cardSpacing: Math.round(body.height * 0.028)

                Text {
                    id: presetsTitle
                    anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: leftPanel._margin; leftMargin: leftPanel._margin }
                    text: "Presets"
                    color: body.fg
                    font.family: body.sfName
                    font.pixelSize: Math.max(10, Math.round(body.height * 0.062))
                    opacity: 0.55
                }

                ListView {
                    id: presetsList
                    anchors {
                        top: presetsTitle.bottom; left: parent.left; right: parent.right; bottom: parent.bottom
                        topMargin: leftPanel._cardSpacing; leftMargin: leftPanel._margin; rightMargin: leftPanel._margin; bottomMargin: leftPanel._margin
                    }
                    model: presetsModel
                    spacing: leftPanel._cardSpacing
                    clip: true
                    delegate: KDETimer.PresetCard {
                        width: presetsList.width
                        label: model.label
                        pillColor: model.pillColor
                        textColor: body.fg
                        fontFamily: body.sfName
                        fontSize: leftPanel._cardSize
                        cardBg: "#ffffff"
                        cardBgOpacity: 0.12
                        cardHoverOpacity: 0.22
                        cardPressOpacity: 0.30
                        active: body.timerState === 0
                        onClicked: {
                            minPicker.setIndex(model.mins);
                            secPicker.setIndex(model.secs);
                            body.selectedMinutes = model.mins;
                            body.selectedSeconds = model.secs;
                            body.startTimer();
                        }
                    }
                }
            }

            // Right panel: Picker / Countdown + Buttons
            Item {
                id: rightPanel
                width: body.isWide ? body.height : body.width
                anchors { top: parent.top; right: parent.right; bottom: parent.bottom }

                Item {
                    id: pickerArea
                    anchors { top: parent.top; left: parent.left; right: parent.right; bottom: buttonRow.top }
                    visible: body.timerState === 0
                    opacity: body.timerState === 0 ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    Row {
                        anchors.centerIn: parent
                        spacing: body._minSide * 0.12
                        KDETimer.CylinderPicker {
                            id: minPicker
                            count: 100
                            label: "min"
                            fontFamily: body.sfName
                            labelFontFamily: body.sfName
                            textColor: body.fg
                            separatorColor: body.fg
                            fontWeight: Font.Medium
                            fontSizeScale: 0.82
                            height: pickerArea.height * 0.86
                            width: body._minSide * 0.22
                            Component.onCompleted: setIndex(1)
                            onCurrentIndexChanged: body.selectedMinutes = currentIndex
                        }
                        KDETimer.CylinderPicker {
                            id: secPicker
                            count: 60
                            label: "sec"
                            fontFamily: body.sfName
                            labelFontFamily: body.sfName
                            textColor: body.fg
                            separatorColor: body.fg
                            fontWeight: Font.Medium
                            fontSizeScale: 0.82
                            height: pickerArea.height * 0.86
                            width: body._minSide * 0.22
                            onCurrentIndexChanged: body.selectedSeconds = currentIndex
                        }
                    }
                }

                Item {
                    id: countdownArea
                    anchors { top: parent.top; left: parent.left; right: parent.right; bottom: buttonRow.top }
                    visible: body.timerState !== 0
                    opacity: body.timerState !== 0 ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    KDETimer.CountdownDisplay {
                        anchors.centerIn: parent
                        width: parent.width * 0.92
                        height: parent.height * 0.75
                        minutes: body.displayMinutes
                        seconds: body.displaySeconds
                        fontFamily: body.sfName
                        textColor: "#FF9F0A"
                        digitOpacity: 1.0
                        flashing: body.timerState === 3
                    }
                }

                Item {
                    id: buttonRow
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: body._minSide * 0.08 }
                    height: body._btnSize

                    KDETimer.TimerButton {
                        diameter: body._btnSize
                        iconSource: Qt.resolvedUrl("kde_widgets/timer/icons/cancel.svg")
                        iconColor: "#ffffff"
                        backgroundColor: Qt.rgba(1, 1, 1, 0.20)
                        visible: body.timerState !== 0
                        opacity: body.timerState !== 0 ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                        anchors.verticalCenter: parent.verticalCenter
                        x: parent.width / 4 - diameter / 2
                        onClicked: body.cancelTimer()
                    }

                    KDETimer.TimerButton {
                        diameter: body._btnSize
                        iconSource: {
                            if (body.timerState === 1) return Qt.resolvedUrl("kde_widgets/timer/icons/pause.svg");
                            if (body.timerState === 3) return Qt.resolvedUrl("kde_widgets/timer/icons/reload.svg");
                            return Qt.resolvedUrl("kde_widgets/timer/icons/play.svg");
                        }
                        iconColor: "#ffffff"
                        backgroundColor: body.timerState === 1 ? Qt.rgba(1, 0.62, 0.04, 0.35) : "#28CD41"
                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        x: body.timerState === 0 ? (parent.width - diameter) / 2 : parent.width * 3 / 4 - diameter / 2
                        anchors.verticalCenter: parent.verticalCenter
                        enabled: body.timerState !== 0 || (body.selectedMinutes > 0 || body.selectedSeconds > 0)
                        opacity: enabled ? 1.0 : 0.35
                        onClicked: {
                            if (body.timerState === 0) body.startTimer();
                            else if (body.timerState === 1) body.pauseTimer();
                            else if (body.timerState === 2) body.resumeTimer();
                            else body.cancelTimer();
                        }
                    }
                }
            }
        }
    }
}
