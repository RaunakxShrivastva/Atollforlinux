import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Shapes

Window {
    id: win
    width: 740
    height: 580
    minimumWidth: 660
    minimumHeight: 500
    visible: true
    title: "Glance — Settings"
    color: "#111114"

    property var settings: typeof settingsCtrl !== "undefined" ? settingsCtrl : null
    property var enroll: typeof enrollCtrl !== "undefined" ? enrollCtrl : null

    property int currentTab: 0
    property bool showEnrollmentSheet: false
    property bool showClearConfirm: false
    property string pendingDeleteId: ""
    property string pendingDeleteName: ""
    property string editingIdentityId: ""

    readonly property color colAccent: settings ? settings.animationColor : "#3499FF"
    readonly property color colGranted: "#30D158"
    readonly property color colDenied: "#E03B2F"
    readonly property color colTextPrimary: "#EEEEEE"
    readonly property color colTextSecondary: "#BFBFBF"
    readonly property color colTextTertiary: "#999999"
    readonly property color colRow: Qt.rgba(1, 1, 1, 0.08)
    readonly property color colRowBorder: Qt.rgba(0.8, 0.8, 0.8, 0.12)

    onClosing: {
        if (settings) settings.stopFaceLab();
        if (enroll) enroll.stop();
    }

    onCurrentTabChanged: {
        if (settings && currentTab !== 8 && settings.faceLabRunning) {
            settings.stopFaceLab();
        }
    }

    // Inline reusable components
    component GlanceSwitch: Item {
        id: sw
        property bool checked: false
        signal toggled(bool value)
        implicitWidth: 42
        implicitHeight: 24
        width: 42
        height: 24

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: sw.checked ? win.colAccent : Qt.rgba(1, 1, 1, 0.18)
            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

            Rectangle {
                width: 18
                height: 18
                radius: 9
                y: 3
                x: sw.checked ? 21 : 3
                color: "#FFFFFF"
                Behavior on x { SpringAnimation { spring: 5.5; damping: 0.55 } }
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sw.toggled(!sw.checked)
        }
    }

    component SettingsCard: Rectangle {
        radius: 16
        color: win.colRow
        border.width: 1
        border.color: win.colRowBorder
        implicitHeight: cardCol.implicitHeight + 24
        default property alias content: cardCol.data
        ColumnLayout {
            id: cardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 10
        }
    }

    component SectionHeader: Text {
        color: win.colTextSecondary
        font.pixelSize: 12
        font.weight: Font.DemiBold
        font.family: "Inter"
        Layout.leftMargin: 6
        Layout.topMargin: 6
    }

    // Ambient frosted backdrop gradient
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#191A20" }
            GradientStop { position: 1.0; color: "#0D0E12" }
        }
    }

    // Main split layout: Translucent Sidebar + Detail Pane
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // Translucent Sidebar
        Rectangle {
            id: sidebar
            Layout.preferredWidth: 214
            Layout.fillHeight: true
            color: Qt.rgba(1, 1, 1, 0.045)

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: Qt.rgba(1, 1, 1, 0.09)
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 4

                // Sidebar brand header
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.bottomMargin: 10
                    Layout.topMargin: 4
                    spacing: 10

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 8
                        color: Qt.rgba(win.colAccent.r, win.colAccent.g, win.colAccent.b, 0.18)
                        border.width: 1
                        border.color: Qt.rgba(win.colAccent.r, win.colAccent.g, win.colAccent.b, 0.45)

                        Shape {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeColor: win.colAccent
                                strokeWidth: 1.8
                                capStyle: ShapePath.RoundCap
                                fillColor: "transparent"
                                startX: 4; startY: 5; PathLine { x: 4; y: 7 }
                            }
                            ShapePath {
                                strokeColor: win.colAccent
                                strokeWidth: 1.8
                                capStyle: ShapePath.RoundCap
                                fillColor: "transparent"
                                startX: 12; startY: 5; PathLine { x: 12; y: 7 }
                            }
                            ShapePath {
                                strokeColor: win.colAccent
                                strokeWidth: 1.8
                                capStyle: ShapePath.RoundCap
                                fillColor: "transparent"
                                startX: 4.5; startY: 11
                                PathQuad { x: 11.5; y: 11; controlX: 8; controlY: 14.2 }
                            }
                        }
                    }

                    Text {
                        text: "Glance"
                        color: win.colTextPrimary
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        font.family: "Inter"
                    }
                }

                // Sidebar navigation items
                Repeater {
                    model: [
                        { idx: 0, label: "Identities",       kind: "face",       debugOnly: false },
                        { idx: 1, label: "Unlock & Triggers",kind: "bolt",       debugOnly: false },
                        { idx: 2, label: "Liveness",         kind: "shield",     debugOnly: false },
                        { idx: 3, label: "Appearance",       kind: "sparkle",    debugOnly: false },
                        { idx: 4, label: "Places",           kind: "pin",        debugOnly: false },
                        { idx: 5, label: "Camera & Display", kind: "camera",     debugOnly: false },
                        { idx: 6, label: "Security & Data",  kind: "lock",       debugOnly: false },
                        { idx: 7, label: "About",            kind: "info",       debugOnly: false },
                        { idx: 8, label: "Face Lab",         kind: "flask",      debugOnly: true  }
                    ]

                    delegate: Rectangle {
                        id: navItem
                        required property var modelData
                        readonly property bool isVisibleItem: !modelData.debugOnly || (win.settings && win.settings.faceLabUnlocked)
                        readonly property bool isSelected: win.currentTab === modelData.idx

                        visible: isVisibleItem
                        Layout.fillWidth: true
                        Layout.preferredHeight: isVisibleItem ? 36 : 0
                        radius: 10
                        color: isSelected
                               ? Qt.rgba(1, 1, 1, 0.12)
                               : (navMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                        border.width: isSelected ? 1 : 0
                        border.color: Qt.rgba(1, 1, 1, 0.14)

                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            // Accent indicator pill
                            Rectangle {
                                width: 3
                                height: navItem.isSelected ? 16 : 0
                                radius: 1.5
                                color: win.colAccent
                                Behavior on height { SpringAnimation { spring: 5.0; damping: 0.55 } }
                            }

                            // Vector icon
                            Shape {
                                id: navIcon
                                width: 15
                                height: 15
                                preferredRendererType: Shape.CurveRenderer
                                readonly property color icoCol: navItem.isSelected ? win.colAccent : win.colTextSecondary

                                ShapePath {
                                    strokeColor: navIcon.icoCol
                                    strokeWidth: 1.6
                                    capStyle: ShapePath.RoundCap
                                    joinStyle: ShapePath.RoundJoin
                                    fillColor: "transparent"
                                    startX: navItem.modelData.kind === "face" ? 4.5 : (navItem.modelData.kind === "bolt" ? 9 : 3)
                                    startY: navItem.modelData.kind === "face" ? 5.5 : (navItem.modelData.kind === "bolt" ? 1.5 : 3)
                                    PathLine {
                                        x: navItem.modelData.kind === "face" ? 4.5 : (navItem.modelData.kind === "bolt" ? 4.5 : 12)
                                        y: navItem.modelData.kind === "face" ? 7.5 : (navItem.modelData.kind === "bolt" ? 8.5 : 12)
                                    }
                                    PathLine {
                                        x: navItem.modelData.kind === "bolt" ? 10.5 : (navItem.modelData.kind === "face" ? 4.5 : 12)
                                        y: navItem.modelData.kind === "bolt" ? 8.5 : (navItem.modelData.kind === "face" ? 7.5 : 12)
                                    }
                                }
                            }

                            Text {
                                text: navItem.modelData.label
                                color: navItem.isSelected ? win.colTextPrimary : win.colTextSecondary
                                font.pixelSize: 13
                                font.weight: navItem.isSelected ? Font.DemiBold : Font.Medium
                                font.family: "Inter"
                                Layout.fillWidth: true
                            }
                        }

                        MouseArea {
                            id: navMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.currentTab = navItem.modelData.idx
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                Text {
                    visible: win.settings && win.settings.faceLabUnlocked
                    text: "Face Lab Unlocked"
                    color: win.colGranted
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    Layout.leftMargin: 8
                    Layout.bottomMargin: 4
                }
            }
        }

        // Detail Pane
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            StackLayout {
                id: detailStack
                anchors.fill: parent
                currentIndex: win.currentTab

                // =========================================================
                // 0: IDENTITIES
                // =========================================================
                ScrollView {
                    contentWidth: availableWidth
                    clip: true
                    ColumnLayout {
                        width: parent.width
                        anchors.margins: 22
                        spacing: 14

                        Item { height: 6 }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            Text {
                                text: "Enrolled Identities"
                                color: win.colTextPrimary
                                font.pixelSize: 20
                                font.weight: Font.Bold
                                Layout.fillWidth: true
                            }
                            Button {
                                text: "+ Add Identity"
                                onClicked: {
                                    if (win.settings) win.settings.stopFaceLab();
                                    if (win.enroll) win.enroll.reset();
                                    win.showEnrollmentSheet = true;
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            spacing: 10

                            SettingsCard {
                                Layout.fillWidth: true
                                visible: !win.settings || win.settings.identities.length === 0
                                Text {
                                    text: "No faces enrolled yet"
                                    color: win.colTextPrimary
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    text: "Click \"+ Add Identity\" to enroll your 9-angle encrypted Face ID."
                                    color: win.colTextSecondary
                                    font.pixelSize: 12
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }
                            }

                            Repeater {
                                model: win.settings ? win.settings.identities : []
                                delegate: SettingsCard {
                                    id: identCard
                                    required property var modelData
                                    Layout.fillWidth: true

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        TextField {
                                            visible: win.editingIdentityId === identCard.modelData.id
                                            text: identCard.modelData.name
                                            color: win.colTextPrimary
                                            Layout.fillWidth: true
                                            onAccepted: {
                                                if (win.settings) win.settings.renameIdentity(identCard.modelData.id, text);
                                                win.editingIdentityId = "";
                                            }
                                        }

                                        Text {
                                            visible: win.editingIdentityId !== identCard.modelData.id
                                            text: identCard.modelData.name
                                            color: win.colTextPrimary
                                            font.pixelSize: 14
                                            font.weight: Font.DemiBold
                                            Layout.fillWidth: true
                                        }

                                        Button {
                                            text: win.editingIdentityId === identCard.modelData.id ? "Cancel" : "Rename"
                                            onClicked: {
                                                win.editingIdentityId = (win.editingIdentityId === identCard.modelData.id)
                                                    ? "" : identCard.modelData.id;
                                            }
                                        }

                                        GlanceSwitch {
                                            checked: identCard.modelData.enabled
                                            onToggled: function(val) {
                                                if (win.settings) win.settings.toggleIdentity(identCard.modelData.id, val);
                                            }
                                        }

                                        Button {
                                            text: "Delete"
                                            onClicked: {
                                                win.pendingDeleteId = identCard.modelData.id;
                                                win.pendingDeleteName = identCard.modelData.name;
                                            }
                                        }
                                    }

                                    // Glance capture-quality tick strip
                                    Row {
                                        spacing: 5
                                        Repeater {
                                            model: identCard.modelData.sampleQualities || []
                                            delegate: Rectangle {
                                                required property string modelData
                                                width: 4
                                                height: 18
                                                radius: 2
                                                color: modelData === "good" ? "#85FF77"
                                                     : modelData === "fair" ? "#FFBE54"
                                                     : modelData === "poor" ? "#FF5454"
                                                     : Qt.rgba(1, 1, 1, 0.22)
                                            }
                                        }
                                        Text {
                                            text: "  (" + identCard.modelData.sampleCount + "/9 angles)"
                                            color: win.colTextTertiary
                                            font.pixelSize: 11
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }
                                }
                            }
                        }
                        Item { height: 18 }
                    }
                }

                // =========================================================
                // 1: UNLOCK & TRIGGERS
                // =========================================================
                ScrollView {
                    contentWidth: availableWidth
                    clip: true
                    ColumnLayout {
                        width: parent.width
                        spacing: 12

                        Item { height: 6 }
                        Text {
                            text: "Unlock & Triggers"
                            color: win.colTextPrimary
                            font.pixelSize: 20
                            font.weight: Font.Bold
                            Layout.leftMargin: 22
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            spacing: 12

                            SectionHeader { text: "Triggers" }
                            SettingsCard {
                                Layout.fillWidth: true
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12
                                    Repeater {
                                        model: [
                                            { key: "wake",  label: "On Wake",     active: win.settings ? win.settings.triggerOnWake : true },
                                            { key: "lock",  label: "On Lock",     active: win.settings ? win.settings.triggerOnLock : true },
                                            { key: "space", label: "On Spacebar", active: win.settings ? win.settings.triggerOnSpace : false }
                                        ]
                                        delegate: Rectangle {
                                            id: trigTile
                                            required property var modelData
                                            Layout.fillWidth: true
                                            height: 54
                                            radius: 13
                                            color: modelData.active
                                                   ? Qt.rgba(win.colAccent.r, win.colAccent.g, win.colAccent.b, 0.16)
                                                   : Qt.rgba(1, 1, 1, 0.05)
                                            border.width: modelData.active ? 2 : 1
                                            border.color: modelData.active ? win.colAccent : win.colRowBorder

                                            Behavior on border.color { ColorAnimation { duration: 160 } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: trigTile.modelData.label
                                                color: trigTile.modelData.active ? win.colTextPrimary : win.colTextSecondary
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (!win.settings) return;
                                                    if (trigTile.modelData.key === "wake") win.settings.triggerOnWake = !win.settings.triggerOnWake;
                                                    else if (trigTile.modelData.key === "lock") win.settings.triggerOnLock = !win.settings.triggerOnLock;
                                                    else win.settings.triggerOnSpace = !win.settings.triggerOnSpace;
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            SectionHeader { text: "Recognition" }
                            SettingsCard {
                                Layout.fillWidth: true
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: "Similarity threshold"
                                        color: win.colTextPrimary
                                        font.pixelSize: 13
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        text: win.settings ? win.settings.matchThreshold.toFixed(2) : "0.63"
                                        color: win.colAccent
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                }
                                Slider {
                                    Layout.fillWidth: true
                                    from: 0.50
                                    to: 0.80
                                    stepSize: 0.01
                                    value: win.settings ? win.settings.matchThreshold : 0.63
                                    onMoved: if (win.settings) win.settings.matchThreshold = value
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Less strict (0.58)"; color: win.colTextTertiary; font.pixelSize: 11; Layout.fillWidth: true }
                                    Text { text: "Default (0.63)"; color: win.colTextTertiary; font.pixelSize: 11; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                                    Text { text: "More strict (0.68)"; color: win.colTextTertiary; font.pixelSize: 11; horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }
                                }

                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }

                                RowLayout {
                                    Layout.fillWidth: true
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: "Farther detection distance"; color: win.colTextPrimary; font.pixelSize: 13 }
                                        Text { text: "Recognize faces at a greater distance from the camera."; color: win.colTextTertiary; font.pixelSize: 11 }
                                    }
                                    GlanceSwitch {
                                        checked: win.settings ? win.settings.fartherDistance : false
                                        onToggled: function(v) { if (win.settings) win.settings.fartherDistance = v; }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Play sound on unlock"; color: win.colTextPrimary; font.pixelSize: 13; Layout.fillWidth: true }
                                    GlanceSwitch {
                                        checked: win.settings ? win.settings.playUnlockSound : true
                                        onToggled: function(v) { if (win.settings) win.settings.playUnlockSound = v; }
                                    }
                                }
                            }
                        }
                        Item { height: 18 }
                    }
                }

                // =========================================================
                // 2: LIVENESS
                // =========================================================
                ScrollView {
                    contentWidth: availableWidth
                    clip: true
                    ColumnLayout {
                        width: parent.width
                        spacing: 12

                        Item { height: 6 }
                        Text {
                            text: "Liveness Detection"
                            color: win.colTextPrimary
                            font.pixelSize: 20
                            font.weight: Font.Bold
                            Layout.leftMargin: 22
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            spacing: 10

                            Repeater {
                                model: [
                                    { mode: "off",   title: "Off",   desc: "Disables anti-spoofing checks for the fastest possible unlock." },
                                    { mode: "light", title: "Light", desc: "Checks for natural blinks and subtle head micro-movement." },
                                    { mode: "heavy", title: "Heavy", desc: "3D landmark parallax plus screen-glare and bezel anti-spoof analysis." }
                                ]
                                delegate: Rectangle {
                                    id: liveCard
                                    required property var modelData
                                    readonly property bool selected: win.settings && win.settings.livenessMode === modelData.mode
                                    Layout.fillWidth: true
                                    height: 76
                                    radius: 16
                                    color: selected
                                           ? Qt.rgba(win.colAccent.r, win.colAccent.g, win.colAccent.b, 0.14)
                                           : win.colRow
                                    border.width: selected ? 2 : 1
                                    border.color: selected ? win.colAccent : win.colRowBorder

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 14
                                        spacing: 12

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text {
                                                text: liveCard.modelData.title
                                                color: win.colTextPrimary
                                                font.pixelSize: 14
                                                font.weight: Font.DemiBold
                                            }
                                            Text {
                                                text: liveCard.modelData.desc
                                                color: win.colTextSecondary
                                                font.pixelSize: 12
                                                wrapMode: Text.WordWrap
                                                Layout.fillWidth: true
                                            }
                                        }

                                        Rectangle {
                                            width: 20
                                            height: 20
                                            radius: 10
                                            color: liveCard.selected ? win.colAccent : "transparent"
                                            border.width: 2
                                            border.color: liveCard.selected ? win.colAccent : win.colTextTertiary
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 8
                                                height: 8
                                                radius: 4
                                                color: "#FFFFFF"
                                                visible: liveCard.selected
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (win.settings) win.settings.livenessMode = liveCard.modelData.mode
                                    }
                                }
                            }
                        }
                        Item { height: 18 }
                    }
                }

                // =========================================================
                // 3: APPEARANCE & EDGE LIGHT
                // =========================================================
                ScrollView {
                    contentWidth: availableWidth
                    clip: true
                    ColumnLayout {
                        width: parent.width
                        spacing: 12

                        Item { height: 6 }
                        Text {
                            text: "Appearance & Edge Light"
                            color: win.colTextPrimary
                            font.pixelSize: 20
                            font.weight: Font.Bold
                            Layout.leftMargin: 22
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            spacing: 12

                            SectionHeader { text: "Animation Color" }
                            SettingsCard {
                                Layout.fillWidth: true
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 14
                                    Repeater {
                                        model: ["#3499FF", "#30D158", "#BF5AF2", "#FF9F0A", "#FF375F", "#FFFFFF"]
                                        delegate: Rectangle {
                                            id: swatch
                                            required property string modelData
                                            readonly property bool picked: win.settings && win.settings.animationColor.toUpperCase() === modelData
                                            width: 34
                                            height: 34
                                            radius: 17
                                            color: modelData
                                            border.width: picked ? 3 : 1
                                            border.color: picked ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.25)
                                            scale: picked ? 1.12 : 1.0
                                            Behavior on scale { SpringAnimation { spring: 5.0; damping: 0.45 } }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (win.settings) win.settings.animationColor = swatch.modelData
                                            }
                                        }
                                    }
                                }
                            }

                            SectionHeader { text: "Low Light" }
                            SettingsCard {
                                Layout.fillWidth: true
                                RowLayout {
                                    Layout.fillWidth: true
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: "Edge Light auto-trigger"; color: win.colTextPrimary; font.pixelSize: 13 }
                                        Text { text: "Glows around the screen edges when ambient light is too dark."; color: win.colTextTertiary; font.pixelSize: 11 }
                                    }
                                    GlanceSwitch {
                                        checked: win.settings ? win.settings.edgeLightEnabled : true
                                        onToggled: function(v) { if (win.settings) win.settings.edgeLightEnabled = v; }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }

                                RowLayout {
                                    Layout.fillWidth: true
                                    opacity: (win.settings && win.settings.edgeLightEnabled) ? 1.0 : 0.45
                                    Text { text: "Turn on when"; color: win.colTextPrimary; font.pixelSize: 13; Layout.fillWidth: true }
                                    Button {
                                        text: "Normal"
                                        highlighted: win.settings && win.settings.edgeLightSensitivity === "normal"
                                        enabled: win.settings && win.settings.edgeLightEnabled
                                        onClicked: if (win.settings) win.settings.edgeLightSensitivity = "normal"
                                    }
                                    Button {
                                        text: "Sensitive"
                                        highlighted: win.settings && win.settings.edgeLightSensitivity === "sensitive"
                                        enabled: win.settings && win.settings.edgeLightEnabled
                                        onClicked: if (win.settings) win.settings.edgeLightSensitivity = "sensitive"
                                    }
                                }
                            }
                        }
                        Item { height: 18 }
                    }
                }

                // =========================================================
                // 4: PLACES
                // =========================================================
                ScrollView {
                    contentWidth: availableWidth
                    clip: true
                    ColumnLayout {
                        width: parent.width
                        spacing: 12

                        Item { height: 6 }
                        Text {
                            text: "Trusted Places"
                            color: win.colTextPrimary
                            font.pixelSize: 20
                            font.weight: Font.Bold
                            Layout.leftMargin: 22
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            spacing: 12

                            SettingsCard {
                                Layout.fillWidth: true
                                RowLayout {
                                    Layout.fillWidth: true
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: "Enable Trusted Places"; color: win.colTextPrimary; font.pixelSize: 13 }
                                        Text { text: "Pause Face Unlock when connected outside your trusted Wi-Fi networks."; color: win.colTextTertiary; font.pixelSize: 11 }
                                    }
                                    GlanceSwitch {
                                        checked: win.settings ? win.settings.trustedPlacesEnabled : false
                                        onToggled: function(v) { if (win.settings) win.settings.trustedPlacesEnabled = v; }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Show paused notice on lock screen"; color: win.colTextPrimary; font.pixelSize: 13; Layout.fillWidth: true }
                                    GlanceSwitch {
                                        checked: win.settings ? win.settings.placesShowLockNotice : true
                                        onToggled: function(v) { if (win.settings) win.settings.placesShowLockNotice = v; }
                                    }
                                }
                            }

                            SectionHeader { text: "Trusted Wi-Fi SSIDs" }
                            SettingsCard {
                                Layout.fillWidth: true
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Text {
                                        text: win.settings && win.settings.activeWifiSsid
                                              ? ("Current Wi-Fi: " + win.settings.activeWifiSsid)
                                              : "No active Wi-Fi detected"
                                        color: win.colTextSecondary
                                        font.pixelSize: 12
                                        Layout.fillWidth: true
                                    }
                                    Button {
                                        text: "Add Current Wi-Fi"
                                        enabled: win.settings && win.settings.activeWifiSsid.length > 0
                                        onClicked: if (win.settings) win.settings.addCurrentWifi()
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    TextField {
                                        id: ssidInput
                                        Layout.fillWidth: true
                                        placeholderText: "Enter Wi-Fi SSID manually..."
                                        color: win.colTextPrimary
                                        onAccepted: {
                                            if (win.settings && text.trim().length > 0) {
                                                win.settings.addTrustedSsid(text);
                                                text = "";
                                            }
                                        }
                                    }
                                    Button {
                                        text: "Add"
                                        onClicked: {
                                            if (win.settings && ssidInput.text.trim().length > 0) {
                                                win.settings.addTrustedSsid(ssidInput.text);
                                                ssidInput.text = "";
                                            }
                                        }
                                    }
                                }

                                Repeater {
                                    model: win.settings ? win.settings.trustedSsids : []
                                    delegate: RowLayout {
                                        id: ssidRow
                                        required property string modelData
                                        Layout.fillWidth: true
                                        Text {
                                            text: ssidRow.modelData
                                            color: win.colTextPrimary
                                            font.pixelSize: 13
                                            Layout.fillWidth: true
                                        }
                                        Button {
                                            text: "Remove"
                                            onClicked: if (win.settings) win.settings.removeTrustedSsid(ssidRow.modelData)
                                        }
                                    }
                                }
                            }
                        }
                        Item { height: 18 }
                    }
                }

                // =========================================================
                // 5: CAMERA & DISPLAY
                // =========================================================
                ScrollView {
                    contentWidth: availableWidth
                    clip: true
                    ColumnLayout {
                        width: parent.width
                        spacing: 12

                        Item { height: 6 }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            Text {
                                text: "Camera & Display"
                                color: win.colTextPrimary
                                font.pixelSize: 20
                                font.weight: Font.Bold
                                Layout.fillWidth: true
                            }
                            Button {
                                text: "Refresh"
                                onClicked: if (win.settings) win.settings.refreshDevices()
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            spacing: 12

                            SectionHeader { text: "Webcams (Built-in & External)" }
                            SettingsCard {
                                Layout.fillWidth: true
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Default camera"; color: win.colTextPrimary; font.pixelSize: 13; Layout.fillWidth: true }
                                    ComboBox {
                                        Layout.preferredWidth: 230
                                        model: win.settings ? win.settings.cameras : []
                                        textRole: "name"
                                        currentIndex: {
                                            if (!win.settings) return 0;
                                            for (var i = 0; i < win.settings.cameras.length; i++) {
                                                if (win.settings.cameras[i].index === win.settings.defaultCameraIndex) return i;
                                            }
                                            return 0;
                                        }
                                        onActivated: function(idx) {
                                            if (win.settings && win.settings.cameras[idx]) {
                                                win.settings.defaultCameraIndex = win.settings.cameras[idx].index;
                                            }
                                        }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Built-in display camera"; color: win.colTextPrimary; font.pixelSize: 13; Layout.fillWidth: true }
                                    ComboBox {
                                        Layout.preferredWidth: 230
                                        model: win.settings ? win.settings.cameras : []
                                        textRole: "name"
                                        onActivated: function(idx) {
                                            if (win.settings && win.settings.cameras[idx]) {
                                                win.settings.builtinDisplayCameraIndex = win.settings.cameras[idx].index;
                                            }
                                        }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "External display camera"; color: win.colTextPrimary; font.pixelSize: 13; Layout.fillWidth: true }
                                    ComboBox {
                                        Layout.preferredWidth: 230
                                        model: win.settings ? win.settings.cameras : []
                                        textRole: "name"
                                        onActivated: function(idx) {
                                            if (win.settings && win.settings.cameras[idx]) {
                                                win.settings.externalDisplayCameraIndex = win.settings.cameras[idx].index;
                                            }
                                        }
                                    }
                                }
                            }

                            SectionHeader { text: "Display Assignment" }
                            SettingsCard {
                                Layout.fillWidth: true
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Show Face ID overlay on"; color: win.colTextPrimary; font.pixelSize: 13; Layout.fillWidth: true }
                                    ComboBox {
                                        Layout.preferredWidth: 230
                                        model: win.settings ? win.settings.displays : ["Main Display"]
                                        currentIndex: {
                                            if (!win.settings) return 0;
                                            var idx = win.settings.displays.indexOf(win.settings.preferredDisplayName);
                                            return idx >= 0 ? idx : 0;
                                        }
                                        onActivated: function(idx) {
                                            if (win.settings && win.settings.displays[idx]) {
                                                win.settings.preferredDisplayName = win.settings.displays[idx];
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Item { height: 18 }
                    }
                }

                // =========================================================
                // 6: SECURITY & DATA
                // =========================================================
                ScrollView {
                    contentWidth: availableWidth
                    clip: true
                    ColumnLayout {
                        width: parent.width
                        spacing: 12

                        Item { height: 6 }
                        Text {
                            text: "Security & Data"
                            color: win.colTextPrimary
                            font.pixelSize: 20
                            font.weight: Font.Bold
                            Layout.leftMargin: 22
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            spacing: 12

                            SettingsCard {
                                Layout.fillWidth: true
                                Text { text: "Auto-lock idle session"; color: win.colTextPrimary; font.pixelSize: 13 }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Repeater {
                                        model: [
                                            { days: 7,  label: "7 days" },
                                            { days: 14, label: "14 days" },
                                            { days: 30, label: "30 days" },
                                            { days: 0,  label: "Never" }
                                        ]
                                        delegate: Button {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            text: modelData.label
                                            highlighted: win.settings && win.settings.autoLockDays === modelData.days
                                            onClicked: if (win.settings) win.settings.autoLockDays = modelData.days
                                        }
                                    }
                                }
                            }

                            SettingsCard {
                                Layout.fillWidth: true
                                RowLayout {
                                    Layout.fillWidth: true
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: "Clear All Data"; color: win.colTextPrimary; font.pixelSize: 13; font.weight: Font.DemiBold }
                                        Text { text: "Permanently wipe encrypted face embeddings, keyring key, and settings."; color: win.colTextTertiary; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                                    }
                                    Button {
                                        text: "Clear All Data"
                                        onClicked: win.showClearConfirm = true
                                    }
                                }
                            }
                        }
                        Item { height: 18 }
                    }
                }

                // =========================================================
                // 7: ABOUT (5-tap on icon unlocks Face Lab)
                // =========================================================
                ScrollView {
                    contentWidth: availableWidth
                    clip: true
                    ColumnLayout {
                        width: parent.width
                        spacing: 14

                        Item { height: 14 }

                        // App Icon (Click 5 times to unlock Face Lab)
                        Rectangle {
                            id: aboutIcon
                            Layout.alignment: Qt.AlignHCenter
                            width: 84
                            height: 84
                            radius: 22
                            color: "#1B1D24"
                            border.width: 1
                            border.color: Qt.rgba(win.colAccent.r, win.colAccent.g, win.colAccent.b, 0.45)

                            Shape {
                                anchors.centerIn: parent
                                width: 46
                                height: 46
                                preferredRendererType: Shape.CurveRenderer
                                ShapePath {
                                    strokeColor: win.colAccent
                                    strokeWidth: 3.4
                                    capStyle: ShapePath.RoundCap
                                    fillColor: "transparent"
                                    startX: 14; startY: 14; PathLine { x: 14; y: 20 }
                                }
                                ShapePath {
                                    strokeColor: win.colAccent
                                    strokeWidth: 3.4
                                    capStyle: ShapePath.RoundCap
                                    fillColor: "transparent"
                                    startX: 32; startY: 14; PathLine { x: 32; y: 20 }
                                }
                                ShapePath {
                                    strokeColor: win.colAccent
                                    strokeWidth: 3.4
                                    capStyle: ShapePath.RoundCap
                                    fillColor: "transparent"
                                    startX: 13; startY: 31
                                    PathQuad { x: 33; y: 31; controlX: 23; controlY: 40 }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    aboutIcon.scale = 0.92;
                                    bounceBack.restart();
                                    if (win.settings) {
                                        win.settings.tapAboutIcon();
                                        if (win.settings.faceLabUnlocked) {
                                            win.currentTab = 8;
                                        }
                                    }
                                }
                            }
                            NumberAnimation {
                                id: bounceBack
                                target: aboutIcon
                                property: "scale"
                                to: 1.0
                                duration: 240
                                easing.type: Easing.OutBack
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Glance for Linux"
                            color: win.colTextPrimary
                            font.pixelSize: 22
                            font.weight: Font.Bold
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Version 1.0 (Atoll Integration)"
                            color: win.colTextSecondary
                            font.pixelSize: 12
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            spacing: 10
                            SectionHeader { text: "Credits" }
                            SettingsCard {
                                Layout.fillWidth: true
                                Text { text: "jonnyoo/glance — Original macOS SwiftUI reference"; color: win.colTextPrimary; font.pixelSize: 13 }
                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }
                                Text { text: "InsightFace (ArcFace) — On-device 512-dim face embeddings"; color: win.colTextPrimary; font.pixelSize: 13 }
                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }
                                Text { text: "MediaPipe — 3D facial landmarking & liveness cues"; color: win.colTextPrimary; font.pixelSize: 13 }
                            }
                        }
                        Item { height: 18 }
                    }
                }

                // =========================================================
                // 8: FACE LAB (Unlocked via 5-tap Easter egg)
                // =========================================================
                ScrollView {
                    contentWidth: availableWidth
                    clip: true
                    ColumnLayout {
                        width: parent.width
                        spacing: 12

                        Item { height: 6 }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            Text {
                                text: "Face Lab (Debug)"
                                color: win.colTextPrimary
                                font.pixelSize: 20
                                font.weight: Font.Bold
                                Layout.fillWidth: true
                            }
                            Button {
                                text: (win.settings && win.settings.faceLabRunning) ? "Stop Camera" : "Start Live Test"
                                onClicked: {
                                    if (!win.settings) return;
                                    if (win.settings.faceLabRunning) win.settings.stopFaceLab();
                                    else win.settings.startFaceLab();
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 22
                            Layout.rightMargin: 22
                            spacing: 12

                            SettingsCard {
                                Layout.fillWidth: true
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 220
                                    radius: 12
                                    color: "#0A0A0D"
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        cache: false
                                        asynchronous: false
                                        fillMode: Image.PreserveAspectFit
                                        visible: win.settings && win.settings.faceLabRunning && win.settings.labFrameSeq > 0
                                        source: (win.settings && win.settings.labFrameSeq > 0)
                                                ? ("image://glancecam/frame?" + win.settings.labFrameSeq)
                                                : ""
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !win.settings || !win.settings.faceLabRunning
                                        text: "Click \"Start Live Test\" to inspect similarity, liveness & luminance"
                                        color: win.colTextTertiary
                                        font.pixelSize: 12
                                    }
                                }
                            }

                            SettingsCard {
                                Layout.fillWidth: true
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Face Detected"; color: win.colTextSecondary; font.pixelSize: 12; Layout.fillWidth: true }
                                    Text {
                                        text: (win.settings && win.settings.labFaceDetected)
                                              ? ("Yes" + (win.settings.labMatchedName ? (" (" + win.settings.labMatchedName + ")") : ""))
                                              : "No"
                                        color: (win.settings && win.settings.labFaceDetected) ? win.colGranted : win.colTextPrimary
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                }
                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Similarity"; color: win.colTextSecondary; font.pixelSize: 12; Layout.fillWidth: true }
                                    Text {
                                        text: win.settings ? win.settings.labSimilarity.toFixed(3) : "0.000"
                                        color: win.colAccent
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                }
                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Liveness (" + (win.settings ? win.settings.livenessMode : "light") + ")"; color: win.colTextSecondary; font.pixelSize: 12; Layout.fillWidth: true }
                                    Text {
                                        text: win.settings ? (win.settings.labLivenessScore.toFixed(2) + (win.settings.labLivenessPassed ? " — Passed" : " — Pending")) : "0.00"
                                        color: (win.settings && win.settings.labLivenessPassed) ? win.colGranted : win.colTextPrimary
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                }
                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Luminance"; color: win.colTextSecondary; font.pixelSize: 12; Layout.fillWidth: true }
                                    Text {
                                        text: win.settings ? (win.settings.labLuminance.toFixed(3) + (win.settings.labIsLowLight ? " (Low Light)" : " (OK)")) : "0.000"
                                        color: (win.settings && win.settings.labIsLowLight) ? "#FFBE54" : win.colTextPrimary
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                }
                                Rectangle { Layout.fillWidth: true; height: 1; color: win.colRowBorder }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "FPS"; color: win.colTextSecondary; font.pixelSize: 12; Layout.fillWidth: true }
                                    Text {
                                        text: win.settings ? win.settings.labFps.toFixed(1) : "0.0"
                                        color: win.colTextPrimary
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }
                        }
                        Item { height: 18 }
                    }
                }
            }
        }
    }

    // =========================================================
    // OVERLAY MODAL: ENROLLMENT SHEET (+ Add Identity)
    // =========================================================
    Rectangle {
        anchors.fill: parent
        visible: win.showEnrollmentSheet
        color: Qt.rgba(0, 0, 0, 0.72)

        MouseArea { anchors.fill: parent }

        Loader {
            id: enrollSheetLoader
            anchors.centerIn: parent
            active: win.showEnrollmentSheet
            source: "../enrollment/EnrollmentView.qml"
            onLoaded: {
                if (item && item.closeRequested) {
                    item.closeRequested.connect(function() {
                        if (win.enroll) win.enroll.stop();
                        win.showEnrollmentSheet = false;
                        if (win.settings) win.settings.refreshIdentities();
                    });
                }
                if (win.enroll) {
                    win.enroll.useDummySliders = false;
                }
            }
        }
    }

    // =========================================================
    // OVERLAY MODAL: DELETE IDENTITY CONFIRMATION
    // =========================================================
    Rectangle {
        anchors.fill: parent
        visible: win.pendingDeleteId.length > 0
        color: Qt.rgba(0, 0, 0, 0.65)
        MouseArea { anchors.fill: parent }

        Rectangle {
            anchors.centerIn: parent
            width: 310
            height: 158
            radius: 24
            color: "#1E1E22"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 10
                Text { text: "Delete \"" + win.pendingDeleteName + "\"?"; color: win.colTextPrimary; font.pixelSize: 15; font.weight: Font.Bold }
                Text { text: "This enrolled face will stop being recognized until enrolled again."; color: win.colTextSecondary; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                Item { Layout.fillHeight: true }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Button { Layout.fillWidth: true; text: "Cancel"; onClicked: win.pendingDeleteId = "" }
                    Button {
                        Layout.fillWidth: true
                        text: "Delete"
                        onClicked: {
                            if (win.settings) win.settings.deleteIdentity(win.pendingDeleteId);
                            win.pendingDeleteId = "";
                        }
                    }
                }
            }
        }
    }

    // =========================================================
    // OVERLAY MODAL: CLEAR ALL DATA CONFIRMATION
    // =========================================================
    Rectangle {
        anchors.fill: parent
        visible: win.showClearConfirm
        color: Qt.rgba(0, 0, 0, 0.65)
        MouseArea { anchors.fill: parent }

        Rectangle {
            anchors.centerIn: parent
            width: 320
            height: 168
            radius: 24
            color: "#1E1E22"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 10
                Text { text: "Clear All Data?"; color: win.colTextPrimary; font.pixelSize: 15; font.weight: Font.Bold }
                Text { text: "All enrolled identities, encryption keys, and trusted places will be permanently erased."; color: win.colTextSecondary; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                Item { Layout.fillHeight: true }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Button { Layout.fillWidth: true; text: "Cancel"; onClicked: win.showClearConfirm = false }
                    Button {
                        Layout.fillWidth: true
                        text: "Clear Everything"
                        onClicked: {
                            if (win.settings) win.settings.clearAllData();
                            win.showClearConfirm = false;
                        }
                    }
                }
            }
        }
    }
}
