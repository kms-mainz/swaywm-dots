import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs.components.EvolveUI.components as Components

Components.EButton {
    id: root

    // Safely find active wired or wifi devices
    readonly property var wiredDevice: {
        if (!Networking.devices || !Networking.devices.values) return null
        const list = Networking.devices.values
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].type === DeviceType.Wired && list[i].connected) return list[i]
        }
        return null
    }

    readonly property var wifiDevice: {
        if (!Networking.devices || !Networking.devices.values) return null
        const list = Networking.devices.values
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].type === DeviceType.Wifi) return list[i]
        }
        return null
    }

    readonly property var activeWifiNetwork: {
        if (!wifiDevice || !wifiDevice.networks || !wifiDevice.networks.values) return null
        const nets = wifiDevice.networks.values
        for (let i = 0; i < nets.length; i++) {
            if (nets[i] && nets[i].connected) return nets[i]
        }
        return null
    }

    readonly property bool isWired: wiredDevice !== null
    readonly property bool isWifiConnected: !isWired && activeWifiNetwork !== null
    readonly property bool isConnected: isWired || isWifiConnected
    readonly property int signalPercent: activeWifiNetwork ? Math.round(activeWifiNetwork.signalStrength * 100) : 0

    readonly property color statusColor: {
        if (!isConnected) return theme.errorColor
        if (isWired) return theme.successColor
        if (signalPercent <= 30) return theme.warningColor
        return theme.focusColor
    }

    readonly property string connectionName: {
        if (isWired) return wiredDevice.name || "Ethernet"
        if (isWifiConnected) return activeWifiNetwork.name
        if (!Networking.wifiEnabled) return "Wi-Fi Off"
        return "Offline"
    }

    readonly property string detailText: {
        if (isWired) return "Wired"
        if (isWifiConnected) return signalPercent + "%"
        return ""
    }

    // === EButton styling ===
    size: "xs"
    radius: height / 2
    shadowEnabled: false
    containerColor: popup.isOpen ? theme.secondaryColor : theme.primaryColor
    hoverColor: theme.secondaryColor
    iconColor: statusColor
    textColor: isConnected ? theme.textColor : theme.errorColor
    iconCharacter: {
        if (isWired) return "\uf796"           // ethernet
        if (isWifiConnected) return "\uf1eb"   // wifi
        return "\uf127"                         // link-slash
    }
    text: (hoverHandler.hovered && detailText !== "")
          ? (connectionName + " • " + detailText)
          : connectionName

    Layout.preferredHeight: implicitHeight
    Layout.preferredWidth: implicitWidth

    onClicked: popup.isOpen = !popup.isOpen

    // Passive hover detector (does not interfere with EButton's MouseArea)
    HoverHandler {
        id: hoverHandler
    }

    // Border overlay (since EButton's inner background Rectangle covers root's border)
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        border.width: 1
        border.color: !root.isConnected
                      ? theme.errorColor
                      : (popup.isOpen ? theme.focusColor : theme.borderColor)
        z: 10

        Behavior on border.color {
            ColorAnimation { duration: 200; easing.type: Easing.OutQuad }
        }
    }

    NetworkPopup {
        id: popup
        anchorItem: root
        wifiDevice: root.wifiDevice
        wiredDevice: root.wiredDevice
    }
}
