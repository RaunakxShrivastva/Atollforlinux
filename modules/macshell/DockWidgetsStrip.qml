import QtQuick
import Quickshell
import "../dock/ii/bridge" as IiBridge
import stage.services
import "../dock/ii" as IiDock
import "../dock/ii/utilities/DockUtilityCatalog.js" as DockUtilityCatalog

Item {
    id: strip

    required property var hub
    property var dockWindow: null
    property bool darkMode: true
    property string fontFamily: "Inter Variable"
    property color accent: "#0A84FF"
    property int dockHeight: 68
    property int iconSize: 52

    signal switchToApps()
    signal openSettings()
    signal contextMenuRequested(real cx)
    signal popupHoldChanged(bool held)

    readonly property color fg: darkMode ? Qt.rgba(1, 1, 1, 0.96) : Qt.rgba(0, 0, 0, 0.88)
    readonly property color glassTileBg: darkMode ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.42)
    readonly property color glassTileBorder: darkMode ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.10)

    readonly property int slotExtent: Math.max(44, Math.min(iconSize, dockHeight - 14))
    readonly property int slotHeight: Math.max(48, dockHeight - 10)

    readonly property var dockCfg: IiBridge.Config.options?.dock ?? null
    readonly property bool showMedia: dockCfg ? !!dockCfg.enableMediaWidget : true
    readonly property bool showWeather: dockCfg ? !!dockCfg.enableWeatherWidget : false
    readonly property bool showTasks: dockCfg ? !!dockCfg.enableTasksWidget : false
    readonly property bool showSports: dockCfg ? !!dockCfg.enableSportsWidget : false
    readonly property bool showPhone: dockCfg ? !!dockCfg.showPhoneButton : false
    readonly property var utilityEntries: (dockCfg && Array.isArray(dockCfg.utilityWidgets)) ? dockCfg.utilityWidgets : []

    // Native ii DockContent adapter (Item so DockEditAddButton & DockEditMenu bind cleanly)
    Item {
        id: iiAdapter
        visible: false
        width: 0; height: 0
        readonly property bool isVertical: false
        readonly property string dockPos: "bottom"
        readonly property real effectiveButtonSize: strip.slotExtent
        readonly property real dotMargin: 5
        readonly property real dotMarginV: 4
        readonly property real buttonSlotSize: strip.slotExtent + 10
        readonly property real buttonSlotHeight: strip.slotHeight
        readonly property real magnificationRenderScale: 1.0
        readonly property bool dockWidgetsActive: strip.visible
        readonly property int magnificationTransformOrigin: Item.Bottom
        readonly property var dockWindow: strip.dockWindow
        readonly property var currentScreen: strip.dockWindow ? strip.dockWindow.screen : null
        readonly property bool _hasDockWindow: strip.dockWindow !== null
        readonly property bool editMenuOpen: editMenu.menuOpen
        readonly property var editMenuTarget: editMenu.target
        readonly property string editAddKey: ""
        readonly property bool showMusicPlayer: true
        readonly property bool showPhone: strip.showPhone
        readonly property var dockEdit: ({ cancel: function() { editMenu.close(); } })
        property int _heldCount: 0
        property var _hosts: ({})

        function _getSlotMagScale(slot) { return 1.0; }
        function registerUtilityHost(kind, host) { _hosts[kind] = host; }
        function unregisterUtilityHost(kind, host) { if (_hosts[kind] === host) delete _hosts[kind]; }
        function onButtonEntered(btn) {}
        function onButtonExited(btn) {}
        function startItemDrag(idx, item, x, y) {}
        function moveItemDrag(item, x, y) {}
        function endItemDrag() {}
        function registerContextMenuOpen() {
            _heldCount++;
            strip.popupHoldChanged(_heldCount > 0 || editMenu.active);
        }
        function registerContextMenuClose() {
            if (_heldCount > 0) _heldCount--;
            strip.popupHoldChanged(_heldCount > 0 || editMenu.active);
        }
        function openEditMenu(anchor, target) {
            editMenu.openFor(anchor, target, (target && target.type === "editAdd") ? "add" : "item");
        }
        function setUtilityWide(kind, wide) {
            editCtrl.setWide({ type: "utility", kind: kind, wide: !wide }, wide);
        }
        function removeUtility(kind) {
            editCtrl.remove({ type: "utility", kind: kind });
        }
    }

    IiDock.DockEditController {
        id: editCtrl
        dockContent: iiAdapter
    }

    IiDock.DockEditMenu {
        id: editMenu
        dockContent: iiAdapter
        controller: editCtrl
        onActiveChanged: strip.popupHoldChanged(editMenu.active || iiAdapter._heldCount > 0)
    }

    function utilityWidth(entry) {
        var kind = entry.kind;
        if (!entry.wide) return strip.slotExtent + 6;
        if (kind === "clock") return Math.max(152, Math.round(strip.slotExtent * 2.9));
        var info = DockUtilityCatalog.find(kind);
        var slots = (info && info.wideSlots !== undefined) ? info.wideSlots : 3.0;
        return Math.round(strip.slotExtent * slots);
    }

    implicitWidth: Math.max(200, flick.contentWidth)
    implicitHeight: strip.slotHeight

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: mouse => {
            var p = strip.mapToItem(strip.parent, mouse.x, 0);
            strip.contextMenuRequested(p.x);
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: widgetsRow.implicitWidth
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Row {
            id: widgetsRow
            height: flick.height
            spacing: 8

            // 1. ii Media Widget (compact Liquid Glass pill)
            Rectangle {
                visible: strip.showMedia && mediaW.implicitWidth > 0
                width: visible ? 228 : 0
                height: parent.height - 6
                anchors.verticalCenter: parent.verticalCenter
                radius: 13
                color: strip.glassTileBg
                border.width: 1
                border.color: strip.glassTileBorder
                clip: true

                IiDock.DockMediaWidget {
                    id: mediaW
                    anchors.centerIn: parent
                    width: 222
                    height: parent.height - 4
                    isVertical: false
                    dockContent: iiAdapter
                }
            }

            // 2. ii Weather Widget
            Rectangle {
                visible: strip.showWeather && weatherW.visible && weatherW.implicitWidth > 0
                width: visible ? Math.max(strip.slotExtent + 12, weatherW.implicitWidth + 8) : 0
                height: parent.height - 6
                anchors.verticalCenter: parent.verticalCenter
                radius: 13
                color: strip.glassTileBg
                border.width: 1
                border.color: strip.glassTileBorder
                clip: true

                IiDock.DockWeatherWidget {
                    id: weatherW
                    anchors.centerIn: parent
                    width: implicitWidth
                    height: implicitHeight
                    isVertical: false
                    dockContent: iiAdapter
                }
            }

            // 3. ii Tasks Widget
            Rectangle {
                visible: strip.showTasks && tasksW.visible && tasksW.implicitWidth > 0
                width: visible ? Math.max(strip.slotExtent + 12, tasksW.implicitWidth + 8) : 0
                height: parent.height - 6
                anchors.verticalCenter: parent.verticalCenter
                radius: 13
                color: strip.glassTileBg
                border.width: 1
                border.color: strip.glassTileBorder
                clip: true

                IiDock.DockTasksWidget {
                    id: tasksW
                    anchors.centerIn: parent
                    width: implicitWidth
                    height: implicitHeight
                    isVertical: false
                    dockContent: iiAdapter
                }
            }

            // 4. ii Sports Widget
            Rectangle {
                visible: strip.showSports && sportsW.visible && sportsW.implicitWidth > 0
                width: visible ? Math.max(strip.slotExtent + 12, sportsW.implicitWidth + 8) : 0
                height: parent.height - 6
                anchors.verticalCenter: parent.verticalCenter
                radius: 13
                color: strip.glassTileBg
                border.width: 1
                border.color: strip.glassTileBorder
                clip: true

                IiDock.DockSportsWidget {
                    id: sportsW
                    anchors.centerIn: parent
                    width: implicitWidth
                    height: implicitHeight
                    isVertical: false
                    dockContent: iiAdapter
                }
            }

            // 5. ii Phone Mirror Widget
            Rectangle {
                visible: strip.showPhone && phoneW.visible && phoneW.implicitWidth > 0
                width: visible ? Math.max(strip.slotExtent + 6, phoneW.implicitWidth + 6) : 0
                height: parent.height - 6
                anchors.verticalCenter: parent.verticalCenter
                radius: 13
                color: strip.glassTileBg
                border.width: 1
                border.color: strip.glassTileBorder
                clip: true

                IiDock.DockPhoneWidget {
                    id: phoneW
                    anchors.centerIn: parent
                    width: implicitWidth
                    height: implicitHeight
                    isVertical: false
                    dockContent: iiAdapter
                }
            }

            // 6. All ii Utility Widgets from Config.options.dock.utilityWidgets
            Repeater {
                model: strip.utilityEntries
                delegate: Item {
                    id: utilSlot
                    required property var modelData
                    width: strip.utilityWidth(modelData)
                    height: widgetsRow.height

                    IiDock.DockUtilityWidget {
                        id: uHost
                        anchors.fill: parent
                        isVertical: false
                        dockContent: iiAdapter
                        delegateIndex: -1
                        kind: utilSlot.modelData.kind
                        wide: !!utilSlot.modelData.wide

                        function applyGlassStyle() {
                            var t = uHost.tile;
                            if (!t) return;
                            try {
                                t.surfaceColor = strip.glassTileBg;
                                t.borderColor = strip.glassTileBorder;
                                t.borderWidth = 1;
                                t.contentColor = strip.fg;
                                t.customRadius = 13;
                                t.clip = true;
                            } catch (e) {}
                        }
                        onTileChanged: applyGlassStyle()
                        Component.onCompleted: applyGlassStyle()
                        Connections {
                            target: strip
                            function onDarkModeChanged() { uHost.applyGlassStyle(); }
                        }
                    }
                }
            }

            // 7. Native ii (+) Add-to-Dock button (opens real DockEditAddSheet)
            Item {
                id: addBtnWrap
                width: strip.slotExtent + 6
                height: widgetsRow.height

                IiDock.DockEditAddButton {
                    anchors.centerIn: parent
                    dockContent: iiAdapter
                    anchorTarget: addBtnWrap
                }
            }
        }
    }
}
