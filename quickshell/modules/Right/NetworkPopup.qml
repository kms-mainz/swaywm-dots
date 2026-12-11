import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs.components.EvolveUI.components as Components
PopupWindow {
    id: popupRoot

    required property Item anchorItem
    property var wifiDevice: null
    property var wiredDevice: null
    property bool isOpen: false

    // Sort networks: connected first, then strongest signal
    readonly property var sortedNetworks: {
        if (!wifiDevice || !wifiDevice.networks) return []
        let arr = Array.from(wifiDevice.networks.values).filter(n => n.name !== "")
        arr.sort((a, b) => {
            if (a.connected !== b.connected) return b.connected ? 1 : -1
            return b.signalStrength - a.signalStrength
        })
        return arr
    }

    anchor.item: anchorItem
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 8

    // Fixed window size so Wayland never resizes the popup surface while open
    implicitWidth: 280
    implicitHeight: 380
    color: "transparent"

    // Only the visible card area accepts clicks; space below passes through
    mask: Region {
        id: popupMask
        item: cardContainer
    }

    visible: isOpen || cardContainer.opacity > 0.01

    onIsOpenChanged: {
        if (isOpen && wifiDevice && Networking.wifiEnabled) {
            wifiDevice.scannerEnabled = true
        } else if (!isOpen && wifiDevice) {
            wifiDevice.scannerEnabled = false
        }
    }

    Components.ECard {
        id: cardContainer
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right

        cardColor: theme.primaryColor
        radius: theme.largeBorderRadius + 2
        padding: 14
        shadowEnabled: false

        onHeightChanged: popupMask.changed()

        opacity: popupRoot.isOpen ? 1.0 : 0.0
        scale: popupRoot.isOpen ? 1.0 : 0.94
        transformOrigin: Item.Top

        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
        }
        Behavior on scale {
            NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
        }

        // Header Row with EButton Wi-Fi Toggle
        RowLayout {
            Layout.fillWidth: true
            spacing: theme.smallSpacing

            Text {
                text: "Network"
                color: theme.textColor
                font.pixelSize: 14
                font.bold: true
            }

            Item { Layout.fillWidth: true }

            Components.EButton {
                size: "xs"
                radius: height / 2
                shadowEnabled: false
                iconRotateOnClick: true
                iconCharacter: Networking.wifiEnabled ? "\uf1eb" : "\uf011"
                text: Networking.wifiEnabled ? "On" : "Off"
                containerColor: Networking.wifiEnabled ? theme.focusColor : theme.secondaryColor
                hoverColor: Qt.darker(containerColor, 1.15)
                textColor: Networking.wifiEnabled ? (theme.isDark ? "#000000" : "#FFFFFF") : theme.textColor
                iconColor: textColor
                onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
            }
        }

        // Wired Status Banner (ECard)
        Components.ECard {
            visible: popupRoot.wiredDevice !== null && popupRoot.wiredDevice.connected
            Layout.fillWidth: true
            Layout.topMargin: 6
            cardColor: theme.secondaryColor
            radius: theme.borderRadius + 2
            padding: 10
            shadowEnabled: false

            RowLayout {
                Layout.fillWidth: true
                spacing: theme.smallSpacing

                Text {
                    text: "\uf796" // ethernet
                    color: theme.successColor
                    font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                    font.styleName: "Solid"
                    font.pixelSize: 12
                }
                Text {
                    text: popupRoot.wiredDevice ? popupRoot.wiredDevice.name : "Ethernet"
                    color: theme.textColor
                    font.pixelSize: 12
                    font.bold: true
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Text {
                    text: "Connected"
                    color: theme.successColor
                    font.pixelSize: 11
                }
            }
        }

        // Empty state when Wi-Fi is turned off
        Text {
            visible: !Networking.wifiEnabled && !(popupRoot.wiredDevice && popupRoot.wiredDevice.connected)
            Layout.fillWidth: true
            Layout.topMargin: 8
            Layout.bottomMargin: 4
            horizontalAlignment: Text.AlignHCenter
            text: "Wi-Fi is turned off"
            color: theme.secondaryTextColor
            font.pixelSize: 12
        }

        // Wi-Fi Network List
        ColumnLayout {
            visible: Networking.wifiEnabled && popupRoot.wifiDevice !== null
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 6

            Text {
                text: "Wi-Fi Networks"
                color: theme.secondaryTextColor
                font.pixelSize: 11
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(220, netCol.implicitHeight)
                Layout.maximumHeight: 220
                contentHeight: netCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: netCol
                    width: parent.width
                    spacing: 5

                    Repeater {
                        model: popupRoot.sortedNetworks

                        delegate: Item {
                            required property var modelData
                            readonly property int sigPct: Math.round(modelData.signalStrength * 100)

                            Layout.fillWidth: true
                            implicitHeight: rowCard.implicitHeight

                            Components.ECard {
                                id: rowCard
                                width: parent.width
                                radius: theme.borderRadius + 2
                                padding: 10
                                shadowEnabled: false
                                cardColor: modelData.connected
                                           ? Qt.rgba(theme.focusColor.r, theme.focusColor.g, theme.focusColor.b, 0.18)
                                           : (rowMouse.containsMouse ? Qt.lighter(theme.secondaryColor, 1.15) : theme.secondaryColor)

                                Behavior on cardColor { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: theme.smallSpacing

                                    Text {
                                        text: "\uf1eb"
                                        color: modelData.connected ? theme.focusColor : theme.secondaryTextColor
                                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                        font.styleName: "Solid"
                                        font.pixelSize: 11
                                    }

                                    Text {
                                        text: modelData.name
                                        color: theme.textColor
                                        font.pixelSize: 12
                                        font.bold: modelData.connected
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        visible: modelData.security !== WifiSecurityType.Open
                                        text: "\uf023" // lock
                                        color: theme.secondaryTextColor
                                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                        font.styleName: "Solid"
                                        font.pixelSize: 10
                                    }

                                    Text {
                                        text: modelData.stateChanging ? "..." : (modelData.connected ? "Connected" : sigPct + "%")
                                        color: modelData.connected ? theme.focusColor : theme.secondaryTextColor
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            Rectangle {
                                anchors.fill: rowCard
                                radius: rowCard.radius
                                color: "transparent"
                                border.color: modelData.connected ? theme.focusColor : "transparent"
                                border.width: 1
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: rowCard
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.connected) {
                                        modelData.disconnect()
                                    } else {
                                        modelData.connect()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Outer card border (sibling so it stays outside ECard's ColumnLayout)
    Rectangle {
        anchors.fill: cardContainer
        radius: cardContainer.radius
        color: "transparent"
        border.width: 1
        border.color: theme.borderColor
        opacity: cardContainer.opacity
        scale: cardContainer.scale
        transformOrigin: cardContainer.transformOrigin
    }
}
