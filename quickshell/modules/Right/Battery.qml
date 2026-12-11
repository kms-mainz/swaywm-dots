import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower

Rectangle {
    id: root

    readonly property var bat: UPower.displayDevice
    readonly property bool hasBattery: bat !== null && bat.isLaptopBattery && bat.percentage >= 0
    readonly property int percentage: hasBattery ? Math.round(bat.percentage * 100) : 0
    readonly property bool isCharging: hasBattery && (
        bat.state === UPowerDeviceState.Charging ||
        bat.state === UPowerDeviceState.PendingCharge
    )
    readonly property bool isFull: hasBattery && bat.state === UPowerDeviceState.FullyCharged
    readonly property bool isLow: hasBattery && !isCharging && percentage <= 20
    readonly property bool isCritical: hasBattery && !isCharging && percentage <= 10

    // Bound directly to ETheme.qml from shell.qml
    property color pillBg: theme.primaryColor
    property color pillBorder: theme.borderColor
    property color itemHoverBg: theme.secondaryColor
    property color textColor: theme.textColor
    property color subtextColor: theme.secondaryTextColor
    property color accentColor: theme.focusColor
    property color chargingColor: theme.successColor
    property color warningColor: theme.warningColor
    property color criticalColor: theme.errorColor

    readonly property color statusColor: {
        if (isCritical) return criticalColor
        if (isLow) return warningColor
        if (isCharging || isFull) return chargingColor
        return accentColor
    }

    function formatTime(seconds) {
        if (!seconds || seconds <= 0) return ""
        const totalMins = Math.floor(seconds / 60)
        const hrs = Math.floor(totalMins / 60)
        const mins = totalMins % 60
        if (hrs > 0) return hrs + "h " + mins + "m"
        return mins + "m"
    }

    readonly property string detailText: {
        if (!hasBattery) return ""
        if (isFull) return "Full"
        if (isCharging) {
            const t = formatTime(bat.timeToFull)
            return t !== "" ? t + " to full" : "Charging"
        }
        const t = formatTime(bat.timeToEmpty)
        return t !== "" ? t + " left" : "On battery"
    }

    visible: hasBattery
    radius: height / 2
    color: (hoverMouse.containsMouse || popup.visible) ? itemHoverBg : pillBg
    border.color: (isCritical || isLow) ? statusColor : (popup.visible ? accentColor : pillBorder)
    border.width: 1

    implicitHeight: 30
    implicitWidth: contentRow.implicitWidth + 20

    // Tactile Hover & Click Scale
    scale: hoverMouse.pressed ? 0.96 : (hoverMouse.containsMouse ? 1.03 : 1.0)
    Behavior on scale {
        NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
    }

    // Liquid Width & Color Transitions
    Behavior on implicitWidth {
        NumberAnimation { duration: 260; easing.type: Easing.OutExpo }
    }
    Behavior on color {
        ColorAnimation { duration: 160; easing.type: Easing.OutQuad }
    }
    Behavior on border.color {
        ColorAnimation { duration: 200; easing.type: Easing.OutQuad }
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 7

        // Dynamic Font Awesome 6 Battery Icon
        Text {
            id: batteryIcon
            text: {
                if (root.percentage >= 90) return "\uf240"
                if (root.percentage >= 65) return "\uf241"
                if (root.percentage >= 40) return "\uf242"
                if (root.percentage >= 15) return "\uf243"
                return "\uf244"
            }
            color: root.statusColor
            font.family: "Font Awesome 6 Free"
            font.styleName: "Solid"
            font.pixelSize: 13

            Behavior on color {
                ColorAnimation { duration: 250 }
            }

            SequentialAnimation on opacity {
                running: root.isCritical
                loops: Animation.Infinite
                onRunningChanged: if (!running) batteryIcon.opacity = 1.0

                NumberAnimation { from: 1.0; to: 0.25; duration: 650; easing.type: Easing.InOutSine }
                NumberAnimation { from: 0.25; to: 1.0; duration: 650; easing.type: Easing.InOutSine }
            }
        }

        // Pop-In Lightning Bolt Badge when Charging
        Item {
            id: boltWrapper
            Layout.preferredWidth: root.isCharging ? boltIcon.implicitWidth : 0
            Layout.preferredHeight: boltIcon.implicitHeight
            Layout.leftMargin: root.isCharging ? 0 : -contentRow.spacing
            clip: true

            Behavior on Layout.preferredWidth {
                NumberAnimation { duration: 220; easing.type: Easing.OutBack }
            }
            Behavior on Layout.leftMargin {
                NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
            }

            Text {
                id: boltIcon
                anchors.centerIn: parent
                text: "\uf0e7"
                color: root.chargingColor
                font.family: "Font Awesome 6 Free"
                font.styleName: "Solid"
                font.pixelSize: 10
                scale: root.isCharging ? 1.0 : 0.0
                opacity: root.isCharging ? 1.0 : 0.0

                Behavior on scale {
                    NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                }
                Behavior on opacity {
                    NumberAnimation { duration: 150 }
                }
            }
        }

        // Percentage Label
        Text {
            text: root.percentage + "%"
            color: root.isCritical ? root.criticalColor : root.textColor
            font.pixelSize: 12
            font.bold: true

            Behavior on color {
                ColorAnimation { duration: 200 }
            }
        }

        // Slide-In & Fade Hover Detail Text
        Item {
            id: detailClip
            clip: true
            implicitHeight: detailLabel.implicitHeight
            implicitWidth: hoverMouse.containsMouse && root.detailText !== ""
                           ? detailLabel.implicitWidth + 4 : 0
            opacity: hoverMouse.containsMouse && root.detailText !== "" ? 1.0 : 0.0

            Behavior on implicitWidth {
                NumberAnimation { duration: 260; easing.type: Easing.OutExpo }
            }
            Behavior on opacity {
                NumberAnimation { duration: 200; easing.type: Easing.OutQuad }
            }

            Text {
                id: detailLabel
                anchors.verticalCenter: parent.verticalCenter
                x: hoverMouse.containsMouse ? 4 : -8
                text: "• " + root.detailText
                color: root.subtextColor
                font.pixelSize: 11

                Behavior on x {
                    NumberAnimation { duration: 260; easing.type: Easing.OutExpo }
                }
            }
        }
    }

    MouseArea {
        id: hoverMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: popup.isOpen = !popup.isOpen
    }

    // Separate Popup Component
    BatteryPopup {
        id: popup
        anchorItem: root
    }
}


