import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

Rectangle {
    id: root

    // Pass your PanelWindow (e.g., barWindow: bar) from Bar.qml
    required property var barWindow

    // State & Behavior
    property bool expanded: true
    property var activeMenu: null

    // Bound directly to ETheme.qml
    property color pillBg: theme.primaryColor
    property color pillBorder: theme.borderColor
    property color itemHoverBg: theme.secondaryColor
    property color textColor: theme.textColor
    property color subtextColor: theme.secondaryTextColor
    property color accentColor: theme.focusColor
    property color alertColor: theme.errorColor

    // Check if any hidden tray item needs attention
    readonly property bool hasAttentionItem: {
        for (let i = 0; i < SystemTray.items.values.length; i++) {
            if (SystemTray.items.values[i].status === Status.NeedsAttention)
                return true
        }
        return false
    }

    // Auto-expand drawer when an app requests attention
    onHasAttentionItemChanged: {
        if (hasAttentionItem && !expanded)
            expanded = true
    }

    visible: SystemTray.items.values.length > 0
    radius: height / 2
    color: pillBg
    border.color: hasAttentionItem ? alertColor : pillBorder
    border.width: 1

    implicitHeight: 30
    implicitWidth: contentRow.implicitWidth + 16

    Behavior on implicitWidth {
        NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
    }
    Behavior on border.color {
        ColorAnimation { duration: 200 }
    }

    function closeActiveMenu() {
        if (activeMenu) {
            activeMenu.closeAll()
            activeMenu = null
        }
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        // Collapse / Expand Toggle Button
        Rectangle {
            id: toggleBtn
            implicitWidth: 22
            implicitHeight: 22
            radius: 11
            color: toggleMouse.containsMouse ? root.itemHoverBg : "transparent"

            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: "\uf053"
                color: root.hasAttentionItem ? root.alertColor : root.subtextColor
                font.family: "Font Awesome 6 Free"
                font.pixelSize: 11
                rotation: root.expanded ? 180 : 0

                Behavior on rotation {
                    NumberAnimation { duration: 220; easing.type: Easing.OutBack }
                }
            }

            // Item count badge when collapsed
            Rectangle {
                visible: !root.expanded && SystemTray.items.values.length > 0
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: 7
                height: 7
                radius: 3.5
                color: root.hasAttentionItem ? root.alertColor : root.accentColor
            }

            MouseArea {
                id: toggleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.closeActiveMenu()
                    root.expanded = !root.expanded
                }
            }
        }

        // Sliding Tray Icons Container
        Item {
            id: drawerClip
            clip: true
            implicitHeight: 24
            implicitWidth: root.expanded ? iconsRow.implicitWidth : 0
            opacity: root.expanded ? 1.0 : 0.0

            Behavior on implicitWidth {
                NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
            }
            Behavior on opacity {
                NumberAnimation { duration: 180 }
            }

            RowLayout {
                id: iconsRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    model: SystemTray.items

                    delegate: Rectangle {
                        id: trayItem
                        required property SystemTrayItem modelData

                        readonly property bool isAttention: modelData.status === Status.NeedsAttention
                        readonly property bool isPassive: modelData.status === Status.Passive

                        implicitWidth: 24
                        implicitHeight: 24
                        radius: 12
                        color: itemMouse.containsMouse || menuPopup.visible
                               ? root.itemHoverBg : "transparent"

                        scale: itemMouse.pressed ? 0.88 : (itemMouse.containsMouse ? 1.08 : 1.0)
                        opacity: isPassive && !itemMouse.containsMouse ? 0.65 : 1.0

                        Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: 100 } }
                        Behavior on opacity { NumberAnimation { duration: 150 } }

                        IconImage {
                            anchors.centerIn: parent
                            implicitWidth: 16
                            implicitHeight: 16
                            source: trayItem.modelData.icon
                            asynchronous: true
                        }

                        // Pulsing NeedsAttention Badge
                        Rectangle {
                            visible: trayItem.isAttention
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 2
                            width: 6
                            height: 6
                            radius: 3
                            color: root.alertColor

                            SequentialAnimation on opacity {
                                running: trayItem.isAttention
                                loops: Animation.Infinite
                                NumberAnimation { from: 1.0; to: 0.25; duration: 650 }
                                NumberAnimation { from: 0.25; to: 1.0; duration: 650 }
                            }
                        }

                        // Custom QML Context Menu
                        TrayMenuPopup {
                            id: menuPopup
                            barWindow: root.barWindow
                            anchorItem: trayItem
                            menuHandle: trayItem.modelData.menu
                            bgColor: root.pillBg
                            borderColor: root.pillBorder
                            hoverColor: root.itemHoverBg
                            textColor: root.textColor
                            subtextColor: root.subtextColor
                            accentColor: root.accentColor
                            onRequestCloseAll: root.closeActiveMenu()
                        }
                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                            onClicked: mouse => {
                                if (mouse.button === Qt.LeftButton) {
                                    root.closeActiveMenu()
                                    if (trayItem.modelData.onlyMenu) {
                                        root.activeMenu = menuPopup
                                        menuPopup.toggle()
                                    } else {
                                        trayItem.modelData.activate()
                                    }
                                } else if (mouse.button === Qt.MiddleButton) {
                                    root.closeActiveMenu()
                                    trayItem.modelData.secondaryActivate()
                                } else if (mouse.button === Qt.RightButton && trayItem.modelData.hasMenu) {
                                    if (root.activeMenu && root.activeMenu !== menuPopup)
                                        root.activeMenu.closeAll()
                                        root.activeMenu = menuPopup
                                        menuPopup.toggle()
                                }
                            }
                            onWheel: wheel => {
                                if (wheel.angleDelta.y !== 0) {
                                    trayItem.modelData.scroll(wheel.angleDelta.y, false)
                                } else if (wheel.angleDelta.x !== 0) {
                                    trayItem.modelData.scroll(wheel.angleDelta.x, true)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}


