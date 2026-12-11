import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import qs.components.EvolveUI.components as Components

PopupWindow {
    id: popupRoot

    required property Item anchorItem
    property PwNode sink: null
    property PwNode source: null
    property var outputSinks: []
    property var inputSources: []
    property var appStreams: []
    property bool isOpen: false
    property string activeTab: "mixer" // "mixer" | "devices"

    signal setVolumeRequested(var node, real vol)
    signal toggleMuteRequested(var node)

    function nodeLabel(node, fallback) {
        if (!node) return fallback
        return (node.properties && node.properties["application.name"])
               || node.nickname
               || node.description
               || node.name
               || fallback
    }

    anchor.item: anchorItem
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 8

    // Fixed window size so Wayland never resizes the popup surface while open
    implicitWidth: 320
    implicitHeight: 460
    color: "transparent"

    mask: Region {
        id: popupMask
        item: cardContainer
    }

    visible: isOpen || cardContainer.opacity > 0.01

    // Reusable ETheme-styled slider
    component VolumeSlider: Item {
        id: slider
        property real value: 0.0
        property bool muted: false
        property color accentColor: theme.focusColor
        signal moved(real newValue)

        readonly property real clamped: Math.max(0.0, Math.min(1.0, value))

        implicitHeight: 20
        Layout.fillWidth: true

        Rectangle {
            id: track
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            height: 6
            radius: 3
            color: Qt.rgba(theme.textColor.r, theme.textColor.g, theme.textColor.b, 0.14)

            Rectangle {
                width: track.width * slider.clamped
                height: parent.height
                radius: parent.radius
                color: slider.muted ? theme.errorColor : slider.accentColor

                Behavior on color { ColorAnimation { duration: 150 } }
            }
        }

        Rectangle {
            id: knob
            width: 14
            height: 14
            radius: 7
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(slider.width - width, slider.width * slider.clamped - width / 2))
            color: sliderMouse.pressed ? Qt.lighter(slider.accentColor, 1.2) : "#FFFFFF"
            border.width: 2
            border.color: slider.muted ? theme.errorColor : slider.accentColor
            scale: sliderMouse.pressed ? 1.15 : (sliderMouse.containsMouse ? 1.06 : 1.0)

            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            id: sliderMouse
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.PointingHandCursor

            function updateFromX(mx) {
                if (width <= 0) return
                const ratio = Math.max(0.0, Math.min(1.0, mx / width))
                slider.moved(ratio)
            }

            onPressed: mouse => updateFromX(mouse.x)
            onPositionChanged: mouse => { if (pressed) updateFromX(mouse.x) }
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const delta = event.angleDelta.y > 0 ? 0.05 : -0.05
                slider.moved(Math.max(0.0, Math.min(1.0, slider.clamped + delta)))
            }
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

        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }

        // Header Row + Tab Switcher
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "Audio"
                color: theme.textColor
                font.pixelSize: 14
                font.bold: true
            }

            Item { Layout.fillWidth: true }

            Components.EButton {
                size: "xs"
                radius: height / 2
                shadowEnabled: false
                iconCharacter: "\uf1de" // sliders
                text: "Mixer"
                containerColor: popupRoot.activeTab === "mixer" ? theme.focusColor : theme.secondaryColor
                hoverColor: popupRoot.activeTab === "mixer"
                            ? Qt.darker(theme.focusColor, 1.1)
                            : Qt.lighter(theme.secondaryColor, 1.15)
                textColor: popupRoot.activeTab === "mixer" ? theme.primaryColor : theme.textColor
                iconColor: textColor
                onClicked: popupRoot.activeTab = "mixer"
            }

            Components.EButton {
                size: "xs"
                radius: height / 2
                shadowEnabled: false
                iconCharacter: "\uf025" // headphones
                text: "Devices"
                containerColor: popupRoot.activeTab === "devices" ? theme.focusColor : theme.secondaryColor
                hoverColor: popupRoot.activeTab === "devices"
                            ? Qt.darker(theme.focusColor, 1.1)
                            : Qt.lighter(theme.secondaryColor, 1.15)
                textColor: popupRoot.activeTab === "devices" ? theme.primaryColor : theme.textColor
                iconColor: textColor
                onClicked: popupRoot.activeTab = "devices"
            }
        }

        // ================= MIXER TAB =================
        ColumnLayout {
            visible: popupRoot.activeTab === "mixer"
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 8

            // Master Output Card
            Components.ECard {
                id: masterCard
                Layout.fillWidth: true
                cardColor: theme.secondaryColor
                radius: theme.borderRadius + 2
                padding: 10
                shadowEnabled: false

                readonly property bool muted: popupRoot.sink?.audio?.muted ?? false
                readonly property real vol: popupRoot.sink?.audio?.volume ?? 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Components.EButton {
                        size: "xs"
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: 14
                        shadowEnabled: false
                        text: ""
                        iconCharacter: masterCard.muted ? "\uf6a9" : "\uf028"
                        containerColor: masterCard.muted ? theme.errorColor : theme.primaryColor
                        hoverColor: Qt.lighter(containerColor, 1.15)
                        iconColor: masterCard.muted ? "#FFFFFF" : theme.focusColor
                        onClicked: popupRoot.toggleMuteRequested(popupRoot.sink)
                    }

                    Text {
                        text: popupRoot.nodeLabel(popupRoot.sink, "No Output")
                        color: theme.textColor
                        font.pixelSize: 12
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: masterCard.muted ? "Muted" : Math.round(masterCard.vol * 100) + "%"
                        color: masterCard.muted ? theme.errorColor : theme.secondaryTextColor
                        font.pixelSize: 11
                        font.bold: true
                    }
                }

                VolumeSlider {
                    value: masterCard.vol
                    muted: masterCard.muted
                    accentColor: theme.focusColor
                    onMoved: newVal => {
                        if (popupRoot.sink && popupRoot.sink.audio && popupRoot.sink.audio.muted && newVal > 0) {
                            popupRoot.sink.audio.muted = false
                        }
                        popupRoot.setVolumeRequested(popupRoot.sink, newVal)
                    }
                }
            }

            // Microphone Input Card
            Components.ECard {
                id: micCard
                visible: popupRoot.source !== null
                Layout.fillWidth: true
                cardColor: theme.secondaryColor
                radius: theme.borderRadius + 2
                padding: 10
                shadowEnabled: false

                readonly property bool muted: popupRoot.source?.audio?.muted ?? false
                readonly property real vol: popupRoot.source?.audio?.volume ?? 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Components.EButton {
                        size: "xs"
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: 14
                        shadowEnabled: false
                        text: ""
                        iconCharacter: micCard.muted ? "\uf131" : "\uf130"
                        containerColor: micCard.muted ? theme.errorColor : theme.primaryColor
                        hoverColor: Qt.lighter(containerColor, 1.15)
                        iconColor: micCard.muted ? "#FFFFFF" : theme.successColor
                        onClicked: popupRoot.toggleMuteRequested(popupRoot.source)
                    }

                    Text {
                        text: popupRoot.nodeLabel(popupRoot.source, "Microphone")
                        color: theme.textColor
                        font.pixelSize: 12
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: micCard.muted ? "Muted" : Math.round(micCard.vol * 100) + "%"
                        color: micCard.muted ? theme.errorColor : theme.secondaryTextColor
                        font.pixelSize: 11
                        font.bold: true
                    }
                }

                VolumeSlider {
                    value: micCard.vol
                    muted: micCard.muted
                    accentColor: theme.successColor
                    onMoved: newVal => {
                        if (popupRoot.source && popupRoot.source.audio && popupRoot.source.audio.muted && newVal > 0) {
                            popupRoot.source.audio.muted = false
                        }
                        popupRoot.setVolumeRequested(popupRoot.source, newVal)
                    }
                }
            }

            // Per-Application Mixer Header
            Text {
                text: "Applications"
                color: theme.secondaryTextColor
                font.pixelSize: 11
                Layout.topMargin: 2
            }

            Text {
                visible: popupRoot.appStreams.length === 0
                Layout.fillWidth: true
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                horizontalAlignment: Text.AlignHCenter
                text: "No active audio streams"
                color: theme.secondaryTextColor
                font.pixelSize: 12
            }

            Flickable {
                visible: popupRoot.appStreams.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(180, streamCol.implicitHeight)
                Layout.maximumHeight: 180
                contentHeight: streamCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: streamCol
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: popupRoot.appStreams

                        delegate: Item {
                            required property var modelData
                            readonly property bool muted: modelData?.audio?.muted ?? false
                            readonly property real vol: modelData?.audio?.volume ?? 0
                            readonly property string mediaName: (modelData?.properties && modelData.properties["media.name"]) || ""

                            Layout.fillWidth: true
                            implicitHeight: streamCard.implicitHeight

                            Components.ECard {
                                id: streamCard
                                width: parent.width
                                cardColor: theme.secondaryColor
                                radius: theme.borderRadius + 2
                                padding: 10
                                shadowEnabled: false

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Components.EButton {
                                        size: "xs"
                                        implicitWidth: 26
                                        implicitHeight: 26
                                        radius: 13
                                        shadowEnabled: false
                                        text: ""
                                        iconCharacter: muted ? "\uf6a9" : "\uf001"
                                        containerColor: muted ? theme.errorColor : theme.primaryColor
                                        hoverColor: Qt.lighter(containerColor, 1.15)
                                        iconColor: muted ? "#FFFFFF" : theme.infoColor
                                        onClicked: popupRoot.toggleMuteRequested(modelData)
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            text: popupRoot.nodeLabel(modelData, "Application")
                                            color: theme.textColor
                                            font.pixelSize: 12
                                            font.bold: true
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            visible: mediaName !== "" && mediaName !== popupRoot.nodeLabel(modelData, "")
                                            text: mediaName
                                            color: theme.secondaryTextColor
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    Text {
                                        text: muted ? "Muted" : Math.round(vol * 100) + "%"
                                        color: muted ? theme.errorColor : theme.secondaryTextColor
                                        font.pixelSize: 11
                                    }
                                }

                                VolumeSlider {
                                    value: vol
                                    muted: muted
                                    accentColor: theme.infoColor
                                    onMoved: newVal => {
                                        if (modelData && modelData.audio && modelData.audio.muted && newVal > 0) {
                                            modelData.audio.muted = false
                                        }
                                        popupRoot.setVolumeRequested(modelData, newVal)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ================= DEVICES TAB =================
        ColumnLayout {
            visible: popupRoot.activeTab === "devices"
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 8

            Text {
                text: "Output Devices"
                color: theme.secondaryTextColor
                font.pixelSize: 11
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(145, outCol.implicitHeight)
                Layout.maximumHeight: 145
                contentHeight: outCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: outCol
                    width: parent.width
                    spacing: 5

                    Repeater {
                        model: popupRoot.outputSinks

                        delegate: Item {
                            required property var modelData
                            readonly property bool isActive: popupRoot.sink && modelData && popupRoot.sink.id === modelData.id

                            Layout.fillWidth: true
                            implicitHeight: outCard.implicitHeight

                            Components.ECard {
                                id: outCard
                                width: parent.width
                                radius: theme.borderRadius + 2
                                padding: 10
                                shadowEnabled: false
                                cardColor: isActive
                                           ? Qt.rgba(theme.focusColor.r, theme.focusColor.g, theme.focusColor.b, 0.18)
                                           : (outMouse.containsMouse ? Qt.lighter(theme.secondaryColor, 1.15) : theme.secondaryColor)

                                Behavior on cardColor { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: "\uf028"
                                        color: isActive ? theme.focusColor : theme.secondaryTextColor
                                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                        font.styleName: "Solid"
                                        font.pixelSize: 11
                                    }

                                    Text {
                                        text: popupRoot.nodeLabel(modelData, "Output Device")
                                        color: theme.textColor
                                        font.pixelSize: 12
                                        font.bold: isActive
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        visible: isActive
                                        text: "\uf00c" // check
                                        color: theme.focusColor
                                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                        font.styleName: "Solid"
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            Rectangle {
                                anchors.fill: outCard
                                radius: outCard.radius
                                color: "transparent"
                                border.color: isActive ? theme.focusColor : "transparent"
                                border.width: 1
                            }

                            MouseArea {
                                id: outMouse
                                anchors.fill: outCard
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Pipewire.preferredDefaultAudioSink = modelData
                            }
                        }
                    }
                }
            }

            Text {
                text: "Input Devices"
                color: theme.secondaryTextColor
                font.pixelSize: 11
                Layout.topMargin: 2
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(145, inCol.implicitHeight)
                Layout.maximumHeight: 145
                contentHeight: inCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: inCol
                    width: parent.width
                    spacing: 5

                    Repeater {
                        model: popupRoot.inputSources

                        delegate: Item {
                            required property var modelData
                            readonly property bool isActive: popupRoot.source && modelData && popupRoot.source.id === modelData.id

                            Layout.fillWidth: true
                            implicitHeight: inCard.implicitHeight

                            Components.ECard {
                                id: inCard
                                width: parent.width
                                radius: theme.borderRadius + 2
                                padding: 10
                                shadowEnabled: false
                                cardColor: isActive
                                           ? Qt.rgba(theme.successColor.r, theme.successColor.g, theme.successColor.b, 0.18)
                                           : (inMouse.containsMouse ? Qt.lighter(theme.secondaryColor, 1.15) : theme.secondaryColor)

                                Behavior on cardColor { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: "\uf130"
                                        color: isActive ? theme.successColor : theme.secondaryTextColor
                                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                        font.styleName: "Solid"
                                        font.pixelSize: 11
                                    }

                                    Text {
                                        text: popupRoot.nodeLabel(modelData, "Input Device")
                                        color: theme.textColor
                                        font.pixelSize: 12
                                        font.bold: isActive
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        visible: isActive
                                        text: "\uf00c" // check
                                        color: theme.successColor
                                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                        font.styleName: "Solid"
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            Rectangle {
                                anchors.fill: inCard
                                radius: inCard.radius
                                color: "transparent"
                                border.color: isActive ? theme.successColor : "transparent"
                                border.width: 1
                            }

                            MouseArea {
                                id: inMouse
                                anchors.fill: inCard
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Pipewire.preferredDefaultAudioSource = modelData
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
