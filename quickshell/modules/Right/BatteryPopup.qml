import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs.components.EvolveUI.components as Components

PopupWindow {
    id: popupRoot

    required property Item anchorItem
    property bool isOpen: false

    readonly property var displayBat: UPower.displayDevice
    readonly property int percentage: (displayBat && displayBat.isLaptopBattery)
                                      ? Math.round(displayBat.percentage * 100) : 0
    readonly property bool isCharging: displayBat && (
        displayBat.state === UPowerDeviceState.Charging ||
        displayBat.state === UPowerDeviceState.PendingCharge
    )

    readonly property var physicalBat: {
        const list = UPower.devices.values
        for (let i = 0; i < list.length; i++) {
            if (list[i].isLaptopBattery) return list[i]
        }
        return displayBat
    }

    readonly property int healthPercent: (physicalBat && physicalBat.healthSupported && physicalBat.healthPercentage > 0)
                                         ? Math.round(physicalBat.healthPercentage) : -1

    readonly property string powerDrawText: {
        if (!displayBat || displayBat.changeRate <= 0.1) return "Idle"
        const prefix = isCharging ? "+" : "-"
        return prefix + displayBat.changeRate.toFixed(1) + " W"
    }

    anchor.item: anchorItem
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 8

    implicitWidth: 280
    implicitHeight: Math.max(170, cardContainer.implicitHeight + 24)
    color: "transparent"
    visible: isOpen

    Components.ECard {
        id: cardContainer
        anchors.centerIn: parent
        width: popupRoot.width - 16
        cardColor: theme.primaryColor
        radius: theme.largeBorderRadius
        padding: 14

        opacity: popupRoot.isOpen ? 1.0 : 0.0
        scale: popupRoot.isOpen ? 1.0 : 0.94
        transformOrigin: Item.Top

        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                // Fixed: Added Layout.preferredWidth/Height so RowLayout doesn't collapse it to 0x0
                Components.EHoverCard {
                    Layout.preferredWidth: 96
                    Layout.preferredHeight: 96
                    maxRotationAngle: 12

                    Canvas {
                        id: ring
                        anchors.fill: parent
                        antialiasing: true
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            const cx = width / 2, cy = height / 2
                            const trackW = 6
                            const r = Math.min(width, height) / 2 - trackW
                            const start = -Math.PI / 2
                            const prog = start + Math.PI * 2 * (popupRoot.percentage / 100)

                            ctx.beginPath()
                            ctx.lineWidth = trackW
                            ctx.strokeStyle = Qt.rgba(theme.textColor.r, theme.textColor.g, theme.textColor.b, 0.15)
                            ctx.lineCap = "round"
                            ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                            ctx.stroke()

                            ctx.beginPath()
                            ctx.lineWidth = trackW
                            ctx.strokeStyle = popupRoot.percentage <= 20 ? theme.errorColor
                                            : (popupRoot.isCharging ? theme.successColor : theme.focusColor)
                            ctx.lineCap = "round"
                            ctx.arc(cx, cy, r, start, prog, false)
                            ctx.stroke()
                        }

                        Connections {
                            target: popupRoot
                            function onPercentageChanged() { ring.requestPaint() }
                            function onIsChargingChanged() { ring.requestPaint() }
                            function onIsOpenChanged() { if (popupRoot.isOpen) ring.requestPaint() }
                        }
                        Component.onCompleted: ring.requestPaint()
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: popupRoot.percentage + "%"
                            color: theme.textColor
                            font.pixelSize: 15
                            font.bold: true
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: popupRoot.isCharging ? "Charging" : "Battery"
                            color: theme.secondaryTextColor
                            font.pixelSize: 9
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 42
                        radius: theme.borderRadius
                        color: theme.secondaryColor

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            Text {
                                text: "Health"
                                color: theme.secondaryTextColor
                                font.pixelSize: 10
                            }
                            Text {
                                text: popupRoot.healthPercent > 0 ? popupRoot.healthPercent + "%" : "N/A"
                                color: popupRoot.healthPercent >= 80 ? theme.successColor : theme.warningColor
                                font.pixelSize: 13
                                font.bold: true
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 42
                        radius: theme.borderRadius
                        color: theme.secondaryColor

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            Text {
                                text: "Power Rate"
                                color: theme.secondaryTextColor
                                font.pixelSize: 10
                            }
                            Text {
                                text: popupRoot.powerDrawText
                                color: theme.textColor
                                font.pixelSize: 13
                                font.bold: true
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { label: "Saver", icon: "\uf06c", profile: PowerProfile.PowerSaver, activeColor: theme.successColor },
                        { label: "Balanced", icon: "\uf24e", profile: PowerProfile.Balanced, activeColor: theme.focusColor },
                        { label: "Perf", icon: "\uf625", profile: PowerProfile.Performance, activeColor: theme.warningColor }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isSelected: PowerProfiles.profile === modelData.profile

                        Layout.fillWidth: true
                        implicitHeight: 34
                        radius: theme.borderRadius
                        color: isSelected ? modelData.activeColor
                             : (btnMouse.containsMouse ? Qt.lighter(theme.secondaryColor, 1.15) : theme.secondaryColor)

                        Behavior on color { ColorAnimation { duration: 150 } }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                text: modelData.icon
                                color: isSelected ? theme.primaryColor : theme.textColor
                                font.family: "Font Awesome 6 Free"
                                font.styleName: "Solid"
                                font.pixelSize: 11
                            }
                            Text {
                                text: modelData.label
                                color: isSelected ? theme.primaryColor : theme.textColor
                                font.pixelSize: 11
                                font.bold: isSelected
                            }
                        }

                        MouseArea {
                            id: btnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: PowerProfiles.profile = modelData.profile
                        }
                    }
                }
            }
        }
    }
}

