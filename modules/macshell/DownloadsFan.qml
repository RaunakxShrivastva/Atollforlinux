// COPYRIGHT AND PROVENANCE NOTICE
// Canonical source: https://github.com/lestercorderomurillo/macos-tahoe-liquid-kde
// STRIPPING REQUIRED NOTICES FROM DISTRIBUTED COPIES WILL VIOLATE THE LICENSE.
// A REWRITE BASED ON THIS IMPLEMENTATION STILL DRAWS ON TAHOE. CREDIT THE SOURCE.
//
// SPDX-License-Identifier: GPL-3.0-only
// Ported for Atoll / MacShell (Quickshell) from macos-tahoe-liquid-kde Downloads plasmoid.

import QtQuick
import QtQuick.Controls as Controls

FocusScope {
    id: fan
    required property var files
    property bool dark: true
    property string fontFamily: "SF Pro Text"
    property real availableWidth: 1280
    property real availableHeight: 800
    property bool dragging: false
    signal openFile(url file)
    signal openFolder()
    signal dismissed()
    property real originX: width / 2
    property bool expanded: false
    property real spread: 0
    readonly property int fileCount: files && files.entries ? files.entries.length : 0
    readonly property int levels: Math.max(1, fileCount)
    readonly property real pitch: Math.min(64, Math.max(28,
        (availableHeight - 128) / (levels + 1)))
    readonly property real iconSize: Math.min(56, pitch - 4)
    readonly property real radiusOfArc: pitch / (1.4 * Math.PI / 180)
    readonly property real arcWidth: arcOffset(levels)
    readonly property int arcDirection: width - originX < arcWidth + iconSize / 2 ? -1 : 1
    readonly property real lastIconX: originX + arcDirection * arcWidth
    readonly property bool labelsOnRight: originX < iconSize / 2 + 96
    readonly property real labelLimit: Math.min(256, Math.max(48,
        (labelsOnRight ? width - Math.max(originX, lastIconX) : Math.min(originX, lastIconX)) - iconSize / 2 - 14))

    implicitWidth: Math.min(availableWidth, 600)
    // Clearance above the last icon includes the raised left end of its label.
    implicitHeight: pitch * (levels + 1) + Math.sin(tilt(levels) * Math.PI / 180) * 256 + 8

    function tilt(level: int): real { return 1.4 * (level + 1); }

    function arcOffset(level: int): real {
        // The lowest thumbnail stays on the selector axis throughout the animation.
        return radiusOfArc * (Math.cos(tilt(0) * Math.PI / 180) - Math.cos(tilt(level) * Math.PI / 180));
    }

    function showFan() {
        motion.stop();
        spread = 0;
        expanded = true;
        animateTo(1);
        folderButton.forceActiveFocus(Qt.PopupFocusReason);
    }

    function closeFan() {
        if (expanded) {
            expanded = false;
            animateTo(0);
        } else {
            dismissed();
        }
    }

    function animateTo(target: real) {
        motion.stop();
        motion.to = target;
        motion.duration = Math.max(120, Math.round(300 * Math.abs(target - spread)));
        motion.start();
    }

    NumberAnimation {
        id: motion
        target: fan
        property: "spread"
        easing.type: Easing.OutCubic
        onFinished: if (!fan.expanded) fan.dismissed()
    }
    Keys.onEscapePressed: closeFan()
    MouseArea { anchors.fill: parent; onClicked: fan.closeFan() }

    component FanEntry: FileCard {
        id: item
        required property int level
        readonly property real angle: fan.tilt(level)
        readonly property real pivotX: labelsOnRight ? height / 2 : width - height / 2
        labelsOnRight: fan.labelsOnRight
        dark: fan.dark
        fontFamily: fan.fontFamily
        height: fan.iconSize
        width: implicitWidth
        labelLimit: fan.labelLimit
        previewEnabled: fan.expanded || fan.spread > 0
        // The file icon is the pivot. Every filename follows its tangent.
        x: fan.originX - pivotX + fan.arcDirection * fan.arcOffset(level) * fan.spread
        y: fan.height - height / 2 - ((level + 0.5) * fan.pitch) * fan.spread
        opacity: fan.spread
        enabled: fan.expanded
        transform: Rotation {
            origin.x: item.pivotX
            origin.y: item.height / 2
            angle: fan.arcDirection * item.angle * fan.spread
        }
    }

    Repeater {
        id: stack
        model: fan.files ? fan.files.entries : []
        delegate: FanEntry {
            required property int index
            required property var modelData
            level: index
            directory: modelData.directory
            fileName: modelData.name
            fileUrl: modelData.url
            z: stack.count - index
            onFileOpened: file => fan.openFile(file)
            onDragBegan: fan.dragging = true
            onDragEnded: { fan.dragging = false; fan.closeFan(); }
            KeyNavigation.up: index + 1 < stack.count ? stack.itemAt(index + 1) : folderButton
            KeyNavigation.down: index > 0 ? stack.itemAt(index - 1) : folderButton
        }
    }

    FanEntry {
        id: folderButton
        level: fan.levels
        folderAction: true
        fileName: "Open in Finder"
        fileUrl: ""
        onFileOpened: fan.openFolder()
        KeyNavigation.up: stack.count ? stack.itemAt(0) : null
        KeyNavigation.down: stack.count ? stack.itemAt(stack.count - 1) : null
    }
    Controls.Label {
        visible: !fan.fileCount
        opacity: fan.spread
        x: Math.max(0, Math.min(fan.width - width, fan.originX - width / 2))
        y: fan.height - fan.pitch / 2 - height / 2
        padding: 6
        font.family: fan.fontFamily
        font.pixelSize: 12
        color: fan.dark ? "#ffffff" : "#262628"
        text: "No completed downloads yet"
        background: Rectangle {
            radius: 6
            color: fan.dark ? "#ec343438" : "#edf7fbfc"
        }
    }
}
