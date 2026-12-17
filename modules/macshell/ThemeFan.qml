// Ported from kelian-4/lickintosh (MIT / GPL-3.0 compatible) for Atoll / MacShell
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

Item {
    id: fan

    property bool open: false
    property var dock: null
    property var bar: null
    property bool darkMode: bar ? bar.darkMode : (dock ? dock.darkMode : true)
    property string dockStyle: dock ? dock.dockStyle : "liquid"
    property real glassBlur: dock ? dock.glassBlur : 5
    property string fontFamily: dock ? dock.fontFamily : "SF Pro Text"
    signal closeRequested()

    readonly property real pillW: 260
    readonly property real pillH: 42
    readonly property real gap: 8
    readonly property real slotX: (width - fan.pillW) / 2
    readonly property real labelH: 18

    readonly property var modes: [
        { mode: "liquid", label: "Liquid Glass", icon: "glass" },
        { mode: "light",  label: "Light",        icon: "light" },
        { mode: "dark",   label: "Dark",         icon: "dark" }
    ]

    readonly property var blurPresets: [
        { id: "subtle", label: "Subtle Blur",   blur: 2 },
        { id: "normal", label: "Balanced Blur", blur: 5 },
        { id: "deep",   label: "Deep Frost",    blur: 9 }
    ]

    readonly property int total: 2 + fan.modes.length + fan.blurPresets.length
    readonly property real labelAY: 6
    readonly property real modesY: fan.labelAY + fan.labelH + 8
    readonly property real labelBY: fan.modesY + fan.modes.length * (fan.pillH + fan.gap) + 8
    readonly property real hyprY: fan.labelBY + fan.labelH + 8

    readonly property real stagger: 45
    readonly property real itemDur: 420
    readonly property real span: (fan.total - 1) * fan.stagger + fan.itemDur
    property real prog: 0

    implicitWidth: 288
    implicitHeight: fan.hyprY + fan.blurPresets.length * (fan.pillH + fan.gap) + 6

    NumberAnimation {
        id: progAnim
        target: fan
        property: "prog"
        easing.type: Easing.Linear
    }

    onOpenChanged: {
        progAnim.stop();
        progAnim.from = fan.prog;
        progAnim.to = fan.open ? 1 : 0;
        progAnim.duration = Math.max(1, Math.abs(progAnim.to - fan.prog) * fan.span * (fan.open ? 1 : 0.55));
        progAnim.start();
    }
    Component.onCompleted: {
        if (fan.open) {
            progAnim.stop();
            progAnim.from = 0;
            progAnim.to = 1;
            progAnim.duration = fan.span;
            progAnim.start();
        }
    }

    component Drop: Item {
        id: drop
        property int order: 0
        property real targetY: 0
        readonly property real raw: Math.max(0, Math.min(1, (fan.prog * fan.span - drop.order * fan.stagger) / fan.itemDur))
        readonly property real t: 1 - Math.pow(1 - drop.raw, 3)
        x: fan.slotX
        y: drop.targetY - 28 * (1 - drop.t)
        width: fan.pillW
        opacity: Math.max(0, Math.min(1, drop.t * 1.6))
        scale: 0.94 + 0.06 * drop.t
        visible: drop.t > 0.002
    }

    component FanPill: Rectangle {
        id: pill
        property string label: ""
        property string icon: ""
        property bool picked: false
        signal activated()

        readonly property color inkColor: fan.darkMode ? "#ffffff" : "#1c1c1e"
        readonly property color onPicked: fan.darkMode ? "#000000" : "#ffffff"

        height: fan.pillH
        radius: height / 2
        color: pill.picked
            ? pill.inkColor
            : Qt.rgba(pill.inkColor.r, pill.inkColor.g, pill.inkColor.b, pillMa.containsMouse ? 0.16 : 0.08)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, fan.darkMode ? 0.22 : 0.35)
        Behavior on color { ColorAnimation { duration: 150 } }

        Item {
            visible: pill.icon !== ""
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20

            // Liquid Glass dual-rounded-square glyph
            Item {
                visible: pill.icon === "glass"
                anchors.fill: parent
                Rectangle {
                    x: 0; y: 0; width: 13; height: 13; radius: 4
                    color: "transparent"
                    border.width: 1.6
                    border.color: pill.picked ? pill.onPicked : pill.inkColor
                }
                Rectangle {
                    x: 7; y: 7; width: 13; height: 13; radius: 4
                    color: Qt.rgba((pill.picked ? pill.onPicked : pill.inkColor).r, (pill.picked ? pill.onPicked : pill.inkColor).g, (pill.picked ? pill.onPicked : pill.inkColor).b, 0.35)
                    border.width: 1.6
                    border.color: pill.picked ? pill.onPicked : pill.inkColor
                }
            }

            Image {
                visible: pill.icon !== "glass" && pill.icon !== ""
                anchors.centerIn: parent
                width: 18; height: 18
                sourceSize: Qt.size(36, 36)
                fillMode: Image.PreserveAspectFit
                source: pill.icon === "light"
                    ? Qt.resolvedUrl("assets/lick/brightness/display-brightness-symbolic.svg")
                    : (Quickshell.iconPath("weather-clear-night", true) || "")
            }
        }

        Text {
            anchors.centerIn: parent
            width: parent.width - 84
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: pill.label
            font.family: fan.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: pill.picked ? pill.onPicked : pill.inkColor
        }

        MouseArea {
            id: pillMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.activated()
        }
    }

    Drop {
        order: 0
        targetY: fan.labelAY
        height: fan.labelH
        Text {
            x: 6
            text: "Appearance"
            font.family: fan.fontFamily
            font.pixelSize: 13
            font.weight: Font.Bold
            color: fan.darkMode ? "#ffffff" : "#1c1c1e"
        }
    }

    Repeater {
        model: fan.modes
        delegate: Drop {
            id: modeDrop
            required property var modelData
            required property int index
            order: 1 + modeDrop.index
            targetY: fan.modesY + modeDrop.index * (fan.pillH + fan.gap)
            height: fan.pillH

            FanPill {
                anchors.fill: parent
                label: modeDrop.modelData.label
                icon: modeDrop.modelData.icon
                picked: {
                    if (modeDrop.modelData.mode === "liquid") return fan.dockStyle === "liquid";
                    if (modeDrop.modelData.mode === "light") return fan.dockStyle !== "liquid" && !fan.darkMode;
                    return fan.dockStyle !== "liquid" && fan.darkMode;
                }
                onActivated: {
                    if (modeDrop.modelData.mode === "liquid") {
                        if (fan.dock) fan.dock.dockStyle = "liquid";
                        if (fan.bar) fan.bar.liquidGlassEnabled = true;
                    } else if (modeDrop.modelData.mode === "light") {
                        if (fan.dock) { fan.dock.dockStyle = "blur"; fan.dock.darkMode = false; }
                        if (fan.bar) { fan.bar.liquidGlassEnabled = false; fan.bar.setAppearance("light"); }
                    } else {
                        if (fan.dock) { fan.dock.dockStyle = "blur"; fan.dock.darkMode = true; }
                        if (fan.bar) { fan.bar.liquidGlassEnabled = false; fan.bar.setAppearance("dark"); }
                    }
                }
            }
        }
    }

    Drop {
        order: 1 + fan.modes.length
        targetY: fan.labelBY
        height: fan.labelH
        Text {
            x: 6
            text: "Glass Blur Preset"
            font.family: fan.fontFamily
            font.pixelSize: 13
            font.weight: Font.Bold
            color: fan.darkMode ? "#ffffff" : "#1c1c1e"
        }
    }

    Repeater {
        model: fan.blurPresets
        delegate: Drop {
            id: blurDrop
            required property var modelData
            required property int index
            order: 2 + fan.modes.length + blurDrop.index
            targetY: fan.hyprY + blurDrop.index * (fan.pillH + fan.gap)
            height: fan.pillH

            FanPill {
                anchors.fill: parent
                label: blurDrop.modelData.label
                picked: Math.abs(fan.glassBlur - blurDrop.modelData.blur) < 1.2
                onActivated: if (fan.dock) fan.dock.glassBlur = blurDrop.modelData.blur
            }
        }
    }
}
