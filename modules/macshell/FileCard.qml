// COPYRIGHT AND PROVENANCE NOTICE
// Canonical source: https://github.com/lestercorderomurillo/macos-tahoe-liquid-kde
// STRIPPING REQUIRED NOTICES FROM DISTRIBUTED COPIES WILL VIOLATE THE LICENSE.
// A REWRITE BASED ON THIS IMPLEMENTATION STILL DRAWS ON TAHOE. CREDIT THE SOURCE.
//
// SPDX-License-Identifier: GPL-3.0-only
// Ported for Atoll / MacShell (Quickshell) from macos-tahoe-liquid-kde Downloads plasmoid.

import QtQuick
import QtQuick.Controls as Controls
import Quickshell

Controls.AbstractButton {
    id: card
    required property string fileName
    required property url fileUrl
    signal fileOpened(url file)
    signal dragBegan()
    signal dragEnded()
    property bool dragging: false

    property bool folderAction: false
    property bool directory: false
    property bool previewEnabled: false
    property bool dark: true
    property string fontFamily: "SF Pro Text"
    readonly property bool imageFile: /\.(png|jpe?g|webp|gif|bmp|svg)$/i.test(fileName)
    property bool labelsOnRight: false
    property real labelLimit: 256
    readonly property bool highlighted: hovered || visualFocus
    readonly property color plaque: highlighted ? "#0A84FF"
        : dark ? "#ec343438" : "#edf7fbfc"
    readonly property color ink: highlighted ? "#ffffff"
        : dark ? "#ffffff" : "#262628"

    text: fileName
    padding: 0
    hoverEnabled: true
    implicitWidth: Math.min(label.implicitWidth, labelLimit) + 8 + height
    implicitHeight: 56
    focusPolicy: Qt.StrongFocus
    Accessible.name: fileName
    Accessible.description: folderAction ? fileName : "Open this file, or drag it into an application"
    onClicked: if (!dragging) fileOpened(fileUrl)

    background: Item {}
    contentItem: Item {
        LayoutMirroring.enabled: card.labelsOnRight
        LayoutMirroring.childrenInherit: true
        Controls.Label {
            id: label
            anchors.right: artwork.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, card.labelLimit)
            leftPadding: 12
            rightPadding: 12
            topPadding: 5
            bottomPadding: 5
            font.family: card.fontFamily
            font.pixelSize: 13
            renderType: Text.QtRendering
            text: card.fileName
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            color: card.ink
            background: Rectangle {
                radius: height / 2
                color: card.plaque
                border.width: 1
                border.color: card.dark ? "#24ffffff" : "#18000000"
            }
        }
        Item {
            id: artwork
            anchors.right: parent.right
            width: height
            height: parent.height
            Rectangle {
                anchors.fill: parent
                visible: card.folderAction
                radius: width / 2
                color: card.plaque
                border.width: 1
                border.color: card.dark ? "#24ffffff" : "#18000000"
            }
            Image {
                anchors.centerIn: parent
                width: card.folderAction ? parent.width * 0.52 : parent.width * 0.86
                height: width
                asynchronous: true
                smooth: true
                mipmap: true
                sourceSize: Qt.size(128, 128)
                fillMode: Image.PreserveAspectFit
                source: {
                    let name = "text-x-generic";
                    if (card.folderAction) name = "folder-open";
                    else if (card.directory) name = "folder";
                    else if (/\.pdf$/i.test(card.fileName)) name = "application-pdf";
                    else if (/\.(mp4|webm|mov|mkv)$/i.test(card.fileName)) name = "video-x-generic";
                    else if (/\.(mp3|aac|flac|wav)$/i.test(card.fileName)) name = "audio-x-generic";
                    else if (/\.(zip|gz|tar|7z|xz|rar)$/i.test(card.fileName)) name = "application-x-archive";
                    return Quickshell.iconPath(name, true) || "";
                }
                visible: thumbnail.status !== Image.Ready
            }
            Image {
                id: thumbnail
                anchors.fill: parent
                source: card.previewEnabled && !card.directory && card.imageFile ? card.fileUrl : ""
                sourceSize: Qt.size(128, 128)
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                visible: status === Image.Ready
            }
        }
    }
    Controls.ToolTip {
        visible: label.truncated && card.hovered && !card.dragging
        delay: 500
        text: card.fileName
        contentItem: Controls.Label {
            text: card.fileName
            textFormat: Text.PlainText
        }
    }

    DragHandler {
        id: gesture
        enabled: !card.folderAction
        target: null
        acceptedButtons: Qt.LeftButton
        onActiveChanged: {
            if (active) {
                card.dragging = true;
                card.dragBegan();
                card.grabToImage(result => {
                    if (!gesture.active) {
                        card.dragging = false;
                        card.dragEnded();
                        return;
                    }
                    card.Drag.imageSource = result.url;
                    card.Drag.active = true;
                });
            }
        }
    }
    Drag.dragType: Drag.Automatic
    Drag.mimeData: ({"text/uri-list": fileUrl.toString() + "\r\n"})
    Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction
    Drag.proposedAction: Qt.CopyAction
    Drag.hotSpot: Qt.point(labelsOnRight ? height / 2 : width - height / 2, height / 2)
    Drag.onDragFinished: {
        Drag.active = false;
        dragging = false;
        dragEnded();
    }
}
