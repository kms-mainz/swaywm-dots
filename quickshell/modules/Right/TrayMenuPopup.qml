import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

PopupWindow {
    id: popupRoot
    signal requestCloseAll()

    property var barWindow: null
    property var anchorItem: null
    property var menuHandle: null
    property bool isSubmenu: false

    property color bgColor: theme.primaryColor
    property color borderColor: theme.borderColor
    property color hoverColor: theme.secondaryColor
    property color textColor: theme.textColor
    property color subtextColor: theme.secondaryTextColor
    property color accentColor: theme.focusColor

    visible: false
    color: "transparent"

    anchor.window: barWindow ?? null
    anchor.item: anchorItem ?? null
    anchor.rect.x: isSubmenu && anchorItem ? anchorItem.width + 4 : 0
    anchor.rect.y: isSubmenu ? 0 : (anchorItem ? anchorItem.height + 8 : 30)

    implicitWidth: Math.max(186, menuColumn.implicitWidth + 16)
    implicitHeight: Math.max(40, menuColumn.implicitHeight + 16)

    property var activeSubmenu: null
    property bool hasEnteredOnce: false
    readonly property bool isHovered: popupHover.hovered || (activeSubmenu !== null && activeSubmenu.isHovered)

    function toggle() {
        if (visible) closeAll()
        else visible = true
    }

    function closeAll() {
        autoCloseTimer.stop()
        if (activeSubmenu) {
            activeSubmenu.closeAll()
            activeSubmenu = null
        }
        hasEnteredOnce = false
        visible = false
    }

    // Chỉ tự đóng SAU KHI chuột đã từng đi vào menu và rời ra ngoài
    Timer {
        id: autoCloseTimer
        interval: 450
        repeat: false
        onTriggered: {
            if (!popupRoot.isHovered) {
                popupRoot.closeAll()
                popupRoot.requestCloseAll()
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            hasEnteredOnce = false
        } else {
            autoCloseTimer.stop()
        }
    }

    onIsHoveredChanged: {
        if (isHovered) {
            hasEnteredOnce = true
            autoCloseTimer.stop()
        } else if (visible && hasEnteredOnce) {
            autoCloseTimer.restart()
        }
    }

    QsMenuOpener {
        id: menuOpener
        menu: popupRoot.menuHandle
    }

    Rectangle {
        id: container
        anchors.fill: parent
        radius: 12
        color: popupRoot.bgColor
        border.color: popupRoot.borderColor
        border.width: 1

        // Bắt hover toàn bộ khung popup kể cả khi chuột đang đè lên MouseArea con
        HoverHandler {
            id: popupHover
        }

        opacity: popupRoot.visible ? 1.0 : 0.0
        scale: popupRoot.visible ? 1.0 : 0.94
        transformOrigin: Item.Top

        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

        ColumnLayout {
            id: menuColumn
            anchors.centerIn: parent
            spacing: 2

            Repeater {
                model: menuOpener.children

                delegate: Item {
                    id: entryDelegate
                    required property QsMenuEntry modelData

                    Layout.fillWidth: true
                    implicitWidth: Math.max(170, rowContent.implicitWidth + 20)
                    implicitHeight: modelData.isSeparator ? 9 : 30

                    // Separator Line
                    Rectangle {
                        visible: entryDelegate.modelData.isSeparator
                        anchors.centerIn: parent
                        width: parent.width - 12
                        height: 1
                        color: popupRoot.borderColor
                    }

                    // Menu Row
                    Rectangle {
                        id: rowBg
                        visible: !entryDelegate.modelData.isSeparator
                        anchors.fill: parent
                        radius: 8
                        color: rowMouse.containsMouse && entryDelegate.modelData.enabled
                               ? popupRoot.hoverColor : "transparent"

                        Behavior on color { ColorAnimation { duration: 100 } }

                        RowLayout {
                            id: rowContent
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            // Checkbox / Radio indicator
                            Text {
                                visible: entryDelegate.modelData.buttonType !== QsMenuButtonType.None
                                text: {
                                    if (entryDelegate.modelData.buttonType === QsMenuButtonType.CheckBox)
                                        return entryDelegate.modelData.checkState === Qt.Checked ? "\uf14a" : "\uf0c8"
                                    if (entryDelegate.modelData.buttonType === QsMenuButtonType.RadioButton)
                                        return entryDelegate.modelData.checkState === Qt.Checked ? "\uf192" : "\uf111"
                                    return ""
                                }
                                color: entryDelegate.modelData.checkState === Qt.Checked
                                       ? popupRoot.accentColor : popupRoot.subtextColor
                                font.family: "Font Awesome 6 Free"
                                font.styleName: "Solid"
                                font.pixelSize: 12
                            }

                            // Label
                            Text {
                                Layout.fillWidth: true
                                text: entryDelegate.modelData.text.replace(/&/g, "")
                                color: entryDelegate.modelData.enabled
                                       ? popupRoot.textColor : popupRoot.subtextColor
                                font.pixelSize: 13
                                elide: Text.ElideRight
                            }

                            // Submenu Arrow
                            Text {
                                visible: entryDelegate.modelData.hasChildren
                                text: "\uf105"
                                color: popupRoot.subtextColor
                                font.family: "Font Awesome 6 Free"
                                font.styleName: "Solid"
                                font.pixelSize: 12
                            }
                        }

                        // Recursive Submenu Loader
                        Loader {
                            id: submenuLoader
                            active: entryDelegate.modelData.hasChildren
                            source: "TrayMenuPopup.qml"
                            onLoaded: {
                                item.barWindow = popupRoot.barWindow
                                item.anchorItem = rowBg
                                item.menuHandle = entryDelegate.modelData
                                item.isSubmenu = true
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: entryDelegate.modelData.enabled

                            onClicked: {
                                if (entryDelegate.modelData.hasChildren) {
                                    if (popupRoot.activeSubmenu && popupRoot.activeSubmenu !== submenuLoader.item) {
                                        popupRoot.activeSubmenu.closeAll()
                                    }
                                    if (submenuLoader.item) {
                                        submenuLoader.item.toggle()
                                        popupRoot.activeSubmenu = submenuLoader.item.visible ? submenuLoader.item : null
                                    }
                                } else {
                                    entryDelegate.modelData.triggered()
                                    popupRoot.closeAll()
                                    popupRoot.requestCloseAll()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

