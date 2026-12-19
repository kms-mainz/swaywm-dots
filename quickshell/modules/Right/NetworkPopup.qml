import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import qs.components.EvolveUI.components as Components

PopupWindow {
    id: popupRoot

    required property Item anchorItem
    property var wifiDevice: null
    property var wiredDevice: null
    property var activeWifiNetwork: null
    property bool isOpen: false

    // Password & Search states
    property var selectedNetwork: null
    property var pendingNetwork: null
    property string passwordDraft: ""
    property string passwordError: ""
    property string searchQuery: ""
    property string localIp: ""
    property bool copiedIp: false

    readonly property string activeInterface: {
        if (wiredDevice && wiredDevice.connected && wiredDevice.name)
            return wiredDevice.name;
        if (wifiDevice && activeWifiNetwork && wifiDevice.name)
            return wifiDevice.name;
        return "";
    }

    readonly property bool isCaptiveOrLimited: {
        if (typeof Networking.connectivity === "undefined")
            return false;
        return Networking.connectivity === NetworkConnectivity.Portal || Networking.connectivity === NetworkConnectivity.Limited;
    }

    readonly property var filteredNetworks: {
        if (!wifiDevice || !wifiDevice.networks)
            return [];
        const q = searchQuery.trim().toLowerCase();
        let arr = Array.from(wifiDevice.networks.values).filter(n => {
            if (!n || n.name === "")
                return false;
            if (q !== "" && !n.name.toLowerCase().includes(q))
                return false;
            return true;
        });
        arr.sort((a, b) => {
            if (a.connected !== b.connected)
                return b.connected ? 1 : -1;
            if (a.known !== b.known)
                return b.known ? 1 : -1;
            return b.signalStrength - a.signalStrength;
        });
        return arr;
    }

    function signalLabel(pct) {
        if (pct >= 75)
            return "Excellent";
        if (pct >= 50)
            return "Good";
        if (pct >= 25)
            return "Fair";
        return "Weak";
    }

    anchor.item: anchorItem
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 8

    implicitWidth: 300
    implicitHeight: 440
    color: "transparent"

    mask: Region {
        id: popupMask
        item: cardContainer
    }

    visible: isOpen || cardContainer.opacity > 0.01

    onIsOpenChanged: {
        if (isOpen) {
            if (wifiDevice && Networking.wifiEnabled) {
                wifiDevice.scannerEnabled = true;
                rescanSpinAnim.restart();
            }
            if (activeInterface !== "")
                ipProc.running = true;
        } else {
            if (wifiDevice)
                wifiDevice.scannerEnabled = false;
            selectedNetwork = null;
            pendingNetwork = null;
            passwordDraft = "";
            passwordError = "";
            searchQuery = "";
        }
    }

    onActiveInterfaceChanged: {
        localIp = "";
        if (isOpen && activeInterface !== "")
            ipProc.running = true;
    }

    Connections {
        target: popupRoot.pendingNetwork
        ignoreUnknownSignals: true
        function onConnectionFailed(reason) {
            if (popupRoot.pendingNetwork && popupRoot.pendingNetwork.security !== WifiSecurityType.Open) {
                popupRoot.selectedNetwork = popupRoot.pendingNetwork;
                popupRoot.passwordError = "Authentication required or wrong password.";
            }
        }
    }

    Connections {
        target: popupRoot.selectedNetwork
        ignoreUnknownSignals: true
        function onConnectionFailed(reason) {
            popupRoot.passwordError = "Connection failed. Check password.";
        }
    }

    Process {
        id: ipProc
        command: ["sh", "-c", "ip -4 -o addr show dev " + popupRoot.activeInterface + " scope global | awk '{print $4}' | cut -d/ -f1 | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: popupRoot.localIp = text.trim()
        }
    }

    Process {
        id: copyProc
        property string valueToCopy: ""
        command: ["wl-copy", valueToCopy]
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
        scale: popupRoot.isOpen ? 1.0 : 0.92
        transformOrigin: Item.Top

        Behavior on opacity {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            SpringAnimation {
                spring: 3.0
                damping: 0.28
            }
        }

        // ==========================================
        // HEADER: TITLE + IP PILL + RESCAN + TOGGLE
        // ==========================================
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "Network"
                color: theme.textColor
                font.pixelSize: 14
                font.bold: true
            }

            // Active local IP pill (click to copy)
            Rectangle {
                visible: popupRoot.localIp !== ""
                height: 20
                width: ipRow.implicitWidth + 12
                radius: height / 2
                color: popupRoot.copiedIp ? Qt.rgba(theme.successColor.r, theme.successColor.g, theme.successColor.b, 0.2) : theme.secondaryColor

                Behavior on color {
                    ColorAnimation {
                        duration: 180
                    }
                }
                Behavior on width {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }

                Row {
                    id: ipRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        text: popupRoot.copiedIp ? "Copied!" : popupRoot.localIp
                        color: popupRoot.copiedIp ? theme.successColor : theme.secondaryTextColor
                        font.pixelSize: 10
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: popupRoot.copiedIp ? "\uf00c" : "\uf0c5"
                        color: popupRoot.copiedIp ? theme.successColor : theme.secondaryTextColor
                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                        font.styleName: "Solid"
                        font.pixelSize: 9
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        copyProc.valueToCopy = popupRoot.localIp;
                        copyProc.running = true;
                        popupRoot.copiedIp = true;
                        copyResetTimer.restart();
                    }
                }

                Timer {
                    id: copyResetTimer
                    interval: 1500
                    onTriggered: popupRoot.copiedIp = false
                }
            }

            Item {
                Layout.fillWidth: true
            }

            // Smooth 60fps Rescan Button
            Rectangle {
                visible: Networking.wifiEnabled && popupRoot.wifiDevice !== null
                width: 28
                height: 28
                radius: 14
                color: rescanMouse.containsMouse ? Qt.lighter(theme.secondaryColor, 1.18) : theme.secondaryColor
                scale: rescanMouse.pressed ? 0.92 : 1.0

                Behavior on color {
                    ColorAnimation {
                        duration: 140
                    }
                }
                Behavior on scale {
                    SpringAnimation {
                        spring: 2.5
                        damping: 0.25
                    }
                }

                Text {
                    id: rescanIcon
                    anchors.centerIn: parent
                    text: "\uf021"
                    color: rescanSpinAnim.running ? theme.focusColor : theme.textColor
                    font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                    font.styleName: "Solid"
                    font.pixelSize: 11

                    RotationAnimation {
                        id: rescanSpinAnim
                        target: rescanIcon
                        property: "rotation"
                        from: 0
                        to: 360
                        duration: 650
                        easing.type: Easing.InOutCubic
                    }
                }

                MouseArea {
                    id: rescanMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        rescanSpinAnim.restart();
                        if (popupRoot.wifiDevice) {
                            popupRoot.wifiDevice.scannerEnabled = false;
                            popupRoot.wifiDevice.scannerEnabled = true;
                        }
                    }
                }
            }

            // Wi-Fi Power Toggle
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
        // ==========================================
        // CAPTIVE PORTAL / LIMITED CONNECTIVITY ALERT
        // ==========================================
        Components.ECard {
            visible: popupRoot.isCaptiveOrLimited && (popupRoot.activeWifiNetwork !== null || (popupRoot.wiredDevice && popupRoot.wiredDevice.connected))
            Layout.fillWidth: true
            Layout.topMargin: 6
            cardColor: Qt.rgba(theme.warningColor.r, theme.warningColor.g, theme.warningColor.b, 0.16)
            radius: theme.borderRadius + 2
            padding: 8
            shadowEnabled: false
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: "\uf071"
                    color: theme.warningColor
                    font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                    font.styleName: "Solid"
                    font.pixelSize: 11
                }
                Text {
                    text: Networking.connectivity === NetworkConnectivity.Portal ? "Captive portal login required" : "Limited internet connectivity"
                    color: theme.warningColor
                    font.pixelSize: 11
                    Layout.fillWidth: true
                }
            }
        }
        // ==========================================
        // WIRED ETHERNET BANNER
        // ==========================================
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
                    text: "\uf796"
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
        // ==========================================
        // EMPTY STATE WHEN WI-FI IS OFF
        // ==========================================
        Text {
            visible: !Networking.wifiEnabled && !(popupRoot.wiredDevice && popupRoot.wiredDevice.connected)
            Layout.fillWidth: true
            Layout.topMargin: 12
            Layout.bottomMargin: 6
            horizontalAlignment: Text.AlignHCenter
            text: "Wi-Fi is turned off"
            color: theme.secondaryTextColor
            font.pixelSize: 12
        }
        // ==========================================
        // WI-FI SECTION (SEARCH + NETWORK LIST)
        // ==========================================
        ColumnLayout {
            visible: Networking.wifiEnabled && popupRoot.wifiDevice !== null
            Layout.fillWidth: true
            Layout.topMargin: 8
            spacing: 6
            // Search bar (shows automatically when 6+ networks are visible)
            Rectangle {
                visible: popupRoot.wifiDevice && popupRoot.wifiDevice.networks && popupRoot.wifiDevice.networks.values.length >= 6
                Layout.fillWidth: true
                height: 28
                radius: theme.borderRadius + 2
                color: theme.secondaryColor
                border.width: 1
                border.color: searchBox.activeFocus ? theme.focusColor : "transparent"
                Behavior on border.color {
                    ColorAnimation {
                        duration: 150
                    }
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6
                    Text {
                        text: "\uf002"
                        color: theme.secondaryTextColor
                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                        font.styleName: "Solid"
                        font.pixelSize: 10
                    }
                    TextInput {
                        id: searchBox
                        Layout.fillWidth: true
                        color: theme.textColor
                        font.pixelSize: 11
                        clip: true
                        text: popupRoot.searchQuery
                        onTextChanged: popupRoot.searchQuery = text
                        Text {
                            visible: searchBox.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Filter networks..."
                            color: theme.secondaryTextColor
                            font.pixelSize: 11
                        }
                    }
                    Text {
                        visible: searchBox.text.length > 0
                        text: "\uf00d"
                        color: theme.secondaryTextColor
                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                        font.styleName: "Solid"
                        font.pixelSize: 10
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popupRoot.searchQuery = ""
                        }
                    }
                }
            }
            // Network List
            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(260, netCol.implicitHeight)
                Layout.maximumHeight: 260
                contentHeight: netCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Behavior on Layout.preferredHeight {
                    NumberAnimation {
                        duration: 220
                        easing.type: Easing.OutCubic
                    }
                }
                ColumnLayout {
                    id: netCol
                    width: parent.width
                    spacing: 5
                    Repeater {
                        model: popupRoot.filteredNetworks
                        delegate: Item {
                            id: netDelegate
                            required property var modelData
                            required property int index
                            readonly property int sigPct: Math.round(modelData.signalStrength * 100)
                            readonly property bool isPrompting: popupRoot.selectedNetwork === modelData
                            Layout.fillWidth: true
                            implicitHeight: rowCard.implicitHeight
                            opacity: popupRoot.isOpen ? 1.0 : 0.0
                            transform: [
                                Translate {
                                    y: popupRoot.isOpen ? 0 : 8
                                    Behavior on y {
                                        NumberAnimation {
                                            duration: Math.min(350, 160 + netDelegate.index * 28)
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                },
                                Scale {
                                    id: rowPressScale
                                    origin.x: netDelegate.width / 2
                                    origin.y: netDelegate.height / 2
                                    xScale: 1.0
                                    yScale: 1.0
                                    Behavior on xScale {
                                        SpringAnimation {
                                            spring: 2.5
                                            damping: 0.25
                                        }
                                    }
                                    Behavior on yScale {
                                        SpringAnimation {
                                            spring: 2.5
                                            damping: 0.25
                                        }
                                    }
                                }
                            ]
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Math.min(320, 140 + netDelegate.index * 25)
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Components.ECard {
                                id: rowCard
                                width: parent.width
                                radius: theme.borderRadius + 2
                                padding: 10
                                shadowEnabled: false
                                cardColor: modelData.connected ? Qt.rgba(theme.focusColor.r, theme.focusColor.g, theme.focusColor.b, 0.18) : (rowMouse.containsMouse || isPrompting ? Qt.lighter(theme.secondaryColor, 1.15) : theme.secondaryColor)
                                Behavior on cardColor {
                                    ColorAnimation {
                                        duration: 150
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: isPrompting ? 8 : 0
                                    // Main Network Row
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: theme.smallSpacing
                                        Text {
                                            text: "\uf1eb"
                                            color: modelData.connected ? theme.focusColor : theme.secondaryTextColor
                                            opacity: modelData.connected ? 1.0 : Math.max(0.45, modelData.signalStrength)
                                            font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                            font.styleName: "Solid"
                                            font.pixelSize: 11
                                            Behavior on color {
                                                ColorAnimation {
                                                    duration: 180
                                                }
                                            }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                text: modelData.name
                                                color: theme.textColor
                                                font.pixelSize: 12
                                                font.bold: modelData.connected
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                            Text {
                                                visible: modelData.connected || modelData.known
                                                text: modelData.connected ? ("Connected • " + popupRoot.signalLabel(sigPct)) : "Saved"
                                                color: modelData.connected ? theme.focusColor : theme.secondaryTextColor
                                                font.pixelSize: 10
                                            }
                                        }
                                        // Forget Network Button
                                        Text {
                                            visible: modelData.known && !isPrompting
                                            text: "\uf1f8"
                                            color: forgetMouse.containsMouse ? theme.errorColor : theme.secondaryTextColor
                                            font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                            font.styleName: "Solid"
                                            font.pixelSize: 10
                                            z: 5
                                            Behavior on color {
                                                ColorAnimation {
                                                    duration: 140
                                                }
                                            }
                                            MouseArea {
                                                id: forgetMouse
                                                anchors.fill: parent
                                                anchors.margins: -5
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: modelData.forget()
                                            }
                                        }
                                        // Lock Icon (also clickable to enter/change password)
                                        Text {
                                            visible: modelData.security !== WifiSecurityType.Open
                                            text: "\uf023"
                                            color: lockMouse.containsMouse ? theme.focusColor : theme.secondaryTextColor
                                            font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                            font.styleName: "Solid"
                                            font.pixelSize: 10
                                            z: 5
                                            MouseArea {
                                                id: lockMouse
                                                anchors.fill: parent
                                                anchors.margins: -5
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    popupRoot.passwordError = "";
                                                    popupRoot.passwordDraft = "";
                                                    popupRoot.selectedNetwork = isPrompting ? null : modelData;
                                                }
                                            }
                                        }
                                        // Signal Percentage / Connecting Status
                                        Text {
                                            text: modelData.stateChanging ? "..." : (sigPct + "%")
                                            color: modelData.connected ? theme.focusColor : theme.secondaryTextColor
                                            font.pixelSize: 11
                                        }
                                    }
                                    // Animated Inline Password Drawer
                                    FocusScope {
                                        visible: height > 0.5
                                        focus: isPrompting
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: isPrompting ? passCol.implicitHeight : 0
                                        opacity: isPrompting ? 1.0 : 0.0
                                        clip: true
                                        z: 5
                                        Behavior on Layout.preferredHeight {
                                            NumberAnimation {
                                                duration: 220
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                        Behavior on opacity {
                                            NumberAnimation {
                                                duration: 180
                                                easing.type: Easing.OutQuad
                                            }
                                        }
                                        ColumnLayout {
                                            id: passCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            spacing: 6
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6
                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    height: 30
                                                    radius: theme.borderRadius
                                                    color: theme.primaryColor
                                                    border.width: 1
                                                    border.color: passwordInput.activeFocus ? theme.focusColor : theme.borderColor
                                                    Behavior on border.color {
                                                        ColorAnimation {
                                                            duration: 150
                                                        }
                                                    }
                                                    TextInput {
                                                        id: passwordInput
                                                        anchors.fill: parent
                                                        anchors.leftMargin: 8
                                                        anchors.rightMargin: 28
                                                        verticalAlignment: TextInput.AlignVCenter
                                                        color: theme.textColor
                                                        font.pixelSize: 11
                                                        clip: true
                                                        focus: isPrompting
                                                        text: popupRoot.passwordDraft
                                                        onTextChanged: popupRoot.passwordDraft = text
                                                        echoMode: showPassBtn.checked ? TextInput.Normal : TextInput.Password
                                                        onVisibleChanged: {
                                                            if (visible && isPrompting)
                                                                focusTimer.restart();
                                                        }
                                                        Timer {
                                                            id: focusTimer
                                                            interval: 50
                                                            onTriggered: passwordInput.forceActiveFocus()
                                                        }
                                                        Keys.onReturnPressed: connectBtn.clicked()
                                                        Keys.onEnterPressed: connectBtn.clicked()
                                                        Keys.onEscapePressed: {
                                                            popupRoot.selectedNetwork = null;
                                                            popupRoot.passwordDraft = "";
                                                        }
                                                        Text {
                                                            visible: passwordInput.text.length === 0
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            text: "Enter password..."
                                                            color: theme.secondaryTextColor
                                                            font.pixelSize: 11
                                                        }
                                                    }
                                                    Text {
                                                        id: showPassBtn
                                                        property bool checked: false
                                                        anchors.right: parent.right
                                                        anchors.rightMargin: 8
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        text: checked ? "\uf070" : "\uf06e"
                                                        color: theme.secondaryTextColor
                                                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                                        font.styleName: "Solid"
                                                        font.pixelSize: 10
                                                        MouseArea {
                                                            anchors.fill: parent
                                                            anchors.margins: -4
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: showPassBtn.checked = !showPassBtn.checked
                                                        }
                                                    }
                                                }
                                                Components.EButton {
                                                    id: connectBtn
                                                    size: "xs"
                                                    radius: theme.borderRadius
                                                    shadowEnabled: false
                                                    text: "Join"
                                                    containerColor: theme.focusColor
                                                    textColor: theme.isDark ? "#000000" : "#FFFFFF"
                                                    onClicked: {
                                                        if (popupRoot.passwordDraft.length > 0) {
                                                            popupRoot.passwordError = "";
                                                            modelData.connectWithPsk(popupRoot.passwordDraft);
                                                            popupRoot.passwordDraft = "";
                                                            popupRoot.selectedNetwork = null;
                                                        }
                                                    }
                                                }
                                            }
                                            Text {
                                                visible: popupRoot.passwordError !== ""
                                                text: popupRoot.passwordError
                                                color: theme.errorColor
                                                font.pixelSize: 10
                                            }
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                anchors.fill: rowCard
                                radius: rowCard.radius
                                color: "transparent"
                                border.color: (modelData.connected || isPrompting) ? theme.focusColor : "transparent"
                                border.width: 1
                                Behavior on border.color {
                                    ColorAnimation {
                                        duration: 180
                                    }
                                }
                            }
                            MouseArea {
                                id: rowMouse
                                anchors.fill: rowCard
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                visible: !isPrompting
                                onPressed: {
                                    rowPressScale.xScale = 0.97;
                                    rowPressScale.yScale = 0.97;
                                }
                                onReleased: {
                                    rowPressScale.xScale = 1.0;
                                    rowPressScale.yScale = 1.0;
                                }
                                onCanceled: {
                                    rowPressScale.xScale = 1.0;
                                    rowPressScale.yScale = 1.0;
                                }
                                onClicked: {
                                    if (modelData.connected) {
                                        modelData.disconnect();
                                    } else if (!modelData.known && modelData.security !== WifiSecurityType.Open) {
                                        popupRoot.passwordError = "";
                                        popupRoot.passwordDraft = "";
                                        popupRoot.selectedNetwork = modelData;
                                    } else {
                                        popupRoot.pendingNetwork = modelData;
                                        modelData.connect();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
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
