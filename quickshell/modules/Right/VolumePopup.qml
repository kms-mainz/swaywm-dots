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

    // 0 = Devices & Master Tab, 1 = Application Mixer Tab
    property int activeTab: 0

    signal setVolumeRequested(var node, real vol)
    signal toggleMuteRequested(var node)

    readonly property bool allStreamsMuted: {
        if (appStreams.length === 0) return false
        for (let i = 0; i < appStreams.length; i++) {
            if (!(appStreams[i]?.audio?.muted ?? false)) return false
        }
        return true
    }

    function nodeLabel(node, fallback) {
        if (!node) return fallback
        return (node.properties && (node.properties["application.name"] || node.properties["node.description"]))
               || node.nickname
               || node.description
               || node.name
               || fallback
    }

    function streamSubtitle(node) {
        if (!node || !node.properties) return ""
        const title = node.properties["media.name"] || ""
        const app = nodeLabel(node, "")
        if (title !== "" && title !== app) return title
        return node.isSink ? "Playback" : "Capture"
    }

    function resolveAppIcon(node) {
        if (!node || !node.properties) return ""
        const candidates = [
            node.properties["application.icon-name"] || "",
            (node.properties["application.process.binary"] || "").split("/").pop().toLowerCase(),
            (node.properties["application.name"] || "").toLowerCase()
        ]
        for (let i = 0; i < candidates.length; i++) {
            const name = candidates[i]
            if (!name) continue
            const p = Quickshell.iconPath(name, true)
            if (p && p !== "") return p
        }
        return ""
    }

    anchor.item: anchorItem
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 8

    implicitWidth: 325
    implicitHeight: Math.min(520, cardContainer.implicitHeight + 4)
    color: "transparent"

    mask: Region {
        id: popupMask
        item: cardContainer
    }

    visible: isOpen || cardContainer.opacity > 0.01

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
            scale: sliderMouse.pressed ? 1.18 : (sliderMouse.containsMouse ? 1.08 : 1.0)

            Behavior on scale { SpringAnimation { spring: 2.8; damping: 0.25 } }
        }

        MouseArea {
            id: sliderMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            function updateFromX(mx) {
                if (width <= 0) return
                const ratio = Math.max(0.0, Math.min(1.0, mx / width))
                slider.moved(ratio)
            }

            onPressed: mouse => updateFromX(mouse.x)
            onPositionChanged: mouse => {
                if (pressed) updateFromX(mouse.x)
            }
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
        scale: popupRoot.isOpen ? 1.0 : 0.92
        transformOrigin: Item.Top

        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { SpringAnimation { spring: 3.0; damping: 0.28 } }

        // ==========================================
        // HEADER + ANIMATED SLIDING PILL SWITCHER
        // ==========================================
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

            Rectangle {
                height: 28
                width: tabRow.implicitWidth + 6
                radius: height / 2
                color: theme.secondaryColor

                Rectangle {
                    y: 3
                    height: parent.height - 6
                    width: popupRoot.activeTab === 0 ? devTabBtn.width : mixTabBtn.width
                    x: popupRoot.activeTab === 0 ? 3 : (devTabBtn.width + 3)
                    radius: height / 2
                    color: theme.focusColor

                    Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                }

                Row {
                    id: tabRow
                    anchors.centerIn: parent

                    Item {
                        id: devTabBtn
                        width: 78
                        height: 22

                        Row {
                            anchors.centerIn: parent
                            spacing: 4
                            Text {
                                text: "\uf025"
                                font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                font.styleName: "Solid"
                                font.pixelSize: 10
                                color: popupRoot.activeTab === 0 ? (theme.isDark ? "#000000" : "#FFFFFF") : theme.textColor
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Devices"
                                font.pixelSize: 11
                                font.bold: popupRoot.activeTab === 0
                                color: popupRoot.activeTab === 0 ? (theme.isDark ? "#000000" : "#FFFFFF") : theme.textColor
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popupRoot.activeTab = 0
                        }
                    }

                    Item {
                        id: mixTabBtn
                        width: popupRoot.appStreams.length > 0 ? 88 : 74
                        height: 22

                        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 4
                            Text {
                                text: "\uf1de"
                                font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                font.styleName: "Solid"
                                font.pixelSize: 10
                                color: popupRoot.activeTab === 1 ? (theme.isDark ? "#000000" : "#FFFFFF") : theme.textColor
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Mixer"
                                font.pixelSize: 11
                                font.bold: popupRoot.activeTab === 1
                                color: popupRoot.activeTab === 1 ? (theme.isDark ? "#000000" : "#FFFFFF") : theme.textColor
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Rectangle {
                                visible: popupRoot.appStreams.length > 0
                                width: 15
                                height: 15
                                radius: 7.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: popupRoot.activeTab === 1 ? Qt.rgba(0, 0, 0, 0.22) : Qt.rgba(theme.focusColor.r, theme.focusColor.g, theme.focusColor.b, 0.25)
                                Text {
                                    anchors.centerIn: parent
                                    text: popupRoot.appStreams.length
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: popupRoot.activeTab === 1 ? (theme.isDark ? "#000000" : "#FFFFFF") : theme.focusColor
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popupRoot.activeTab = 1
                        }
                    }
                }
            }
        }

        // ==========================================
        // SLIDING VIEWPORT FOR BOTH TABS
        // ==========================================
        Item {
            id: swipeViewport
            Layout.fillWidth: true
            Layout.topMargin: 8
            Layout.preferredHeight: popupRoot.activeTab === 0 ? tab0Content.implicitHeight : tab1Content.implicitHeight
            clip: true
            Behavior on Layout.preferredHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            Row {
                id: tabTrack
                width: swipeViewport.width * 2
                x: -popupRoot.activeTab * swipeViewport.width
                Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                // TAB 0: MASTER OUTPUT, MIC & DEVICE SWITCHER
                ColumnLayout {
                    id: tab0Content
                    width: swipeViewport.width
                    spacing: 8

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
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    text: "Output"
                                    color: theme.secondaryTextColor
                                    font.pixelSize: 10
                                }
                                Text {
                                    text: popupRoot.nodeLabel(popupRoot.sink, "No Output")
                                    color: theme.textColor
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                            Text {
                                text: masterCard.muted ? "Muted" : Math.round(masterCard.vol * 100) + "%"
                                color: masterCard.muted ? theme.errorColor : theme.focusColor
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                        VolumeSlider {
                            value: masterCard.vol
                            muted: masterCard.muted
                            accentColor: theme.focusColor
                            onMoved: newVal => popupRoot.setVolumeRequested(popupRoot.sink, newVal)
                        }
                    }

                    Flickable {
                        visible: popupRoot.outputSinks.length > 1
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(115, outCol.implicitHeight)
                        Layout.maximumHeight: 115
                        contentHeight: outCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: outCol
                            width: parent.width
                            spacing: 4
                            Repeater {
                                model: popupRoot.outputSinks
                                delegate: Item {
                                    required property var modelData
                                    readonly property bool isActive: popupRoot.sink && modelData && popupRoot.sink.id === modelData.id
                                    Layout.fillWidth: true
                                    implicitHeight: outCard.implicitHeight
                                    scale: outMouse.pressed ? 0.97 : 1.0
                                    Behavior on scale { SpringAnimation { spring: 2.5; damping: 0.25 } }

                                    Components.ECard {
                                        id: outCard
                                        width: parent.width
                                        radius: theme.borderRadius + 2
                                        padding: 8
                                        shadowEnabled: false
                                        cardColor: isActive
                                                   ? Qt.rgba(theme.focusColor.r, theme.focusColor.g, theme.focusColor.b, 0.16)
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
                                                font.pixelSize: 10
                                            }
                                            Text {
                                                text: popupRoot.nodeLabel(modelData, "Output Device")
                                                color: theme.textColor
                                                font.pixelSize: 11
                                                font.bold: isActive
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                            Text {
                                                visible: isActive
                                                text: "\uf00c"
                                                color: theme.focusColor
                                                font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                                font.styleName: "Solid"
                                                font.pixelSize: 10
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
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    text: "Microphone"
                                    color: theme.secondaryTextColor
                                    font.pixelSize: 10
                                }
                                Text {
                                    text: popupRoot.nodeLabel(popupRoot.source, "Microphone")
                                    color: theme.textColor
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                            Text {
                                text: micCard.muted ? "Muted" : Math.round(micCard.vol * 100) + "%"
                                color: micCard.muted ? theme.errorColor : theme.successColor
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                        VolumeSlider {
                            value: micCard.vol
                            muted: micCard.muted
                            accentColor: theme.successColor
                            onMoved: newVal => popupRoot.setVolumeRequested(popupRoot.source, newVal)
                        }
                    }

                    Flickable {
                        visible: popupRoot.inputSources.length > 1
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(115, inCol.implicitHeight)
                        Layout.maximumHeight: 115
                        contentHeight: inCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: inCol
                            width: parent.width
                            spacing: 4
                            Repeater {
                                model: popupRoot.inputSources
                                delegate: Item {
                                    required property var modelData
                                    readonly property bool isActive: popupRoot.source && modelData && popupRoot.source.id === modelData.id
                                    Layout.fillWidth: true
                                    implicitHeight: inCard.implicitHeight
                                    scale: inMouse.pressed ? 0.97 : 1.0
                                    Behavior on scale { SpringAnimation { spring: 2.5; damping: 0.25 } }

                                    Components.ECard {
                                        id: inCard
                                        width: parent.width
                                        radius: theme.borderRadius + 2
                                        padding: 8
                                        shadowEnabled: false
                                        cardColor: isActive
                                                   ? Qt.rgba(theme.successColor.r, theme.successColor.g, theme.successColor.b, 0.16)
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
                                                font.pixelSize: 10
                                            }
                                            Text {
                                                text: popupRoot.nodeLabel(modelData, "Input Device")
                                                color: theme.textColor
                                                font.pixelSize: 11
                                                font.bold: isActive
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                            Text {
                                                visible: isActive
                                                text: "\uf00c"
                                                color: theme.successColor
                                                font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                                font.styleName: "Solid"
                                                font.pixelSize: 10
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

                // TAB 1: DEDICATED APPLICATION SOUND MIXER
                ColumnLayout {
                    id: tab1Content
                    width: swipeViewport.width
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: popupRoot.appStreams.length > 0
                                  ? (popupRoot.appStreams.length + (popupRoot.appStreams.length === 1 ? " Active Stream" : " Active Streams"))
                                  : "Application Mixer"
                            color: theme.secondaryTextColor
                            font.pixelSize: 11
                            Layout.fillWidth: true
                        }
                        Components.EButton {
                            visible: popupRoot.appStreams.length > 0
                            size: "xs"
                            radius: height / 2
                            shadowEnabled: false
                            iconCharacter: popupRoot.allStreamsMuted ? "\uf028" : "\uf6a9"
                            text: popupRoot.allStreamsMuted ? "Unmute All" : "Mute All"
                            containerColor: popupRoot.allStreamsMuted ? theme.errorColor : theme.secondaryColor
                            hoverColor: Qt.lighter(containerColor, 1.15)
                            textColor: popupRoot.allStreamsMuted ? "#FFFFFF" : theme.textColor
                            iconColor: textColor
                            onClicked: {
                                const targetMute = !popupRoot.allStreamsMuted
                                for (let i = 0; i < popupRoot.appStreams.length; i++) {
                                    const s = popupRoot.appStreams[i]
                                    if (s && s.ready && s.audio) s.audio.muted = targetMute
                                }
                            }
                        }
                    }

                    Components.ECard {
                        visible: popupRoot.appStreams.length === 0
                        Layout.fillWidth: true
                        cardColor: theme.secondaryColor
                        radius: theme.borderRadius + 2
                        padding: 20
                        shadowEnabled: false

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: "\uf001"
                                color: theme.secondaryTextColor
                                opacity: 0.6
                                font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                font.styleName: "Solid"
                                font.pixelSize: 20
                                Layout.alignment: Qt.AlignHCenter
                            }
                            Text {
                                text: "No apps are playing audio"
                                color: theme.textColor
                                font.pixelSize: 12
                                font.bold: true
                                Layout.alignment: Qt.AlignHCenter
                            }
                            Text {
                                text: "Start audio in a browser, player, or game to control its volume here."
                                color: theme.secondaryTextColor
                                font.pixelSize: 10
                                wrapMode: Text.WordWrap
                                horizontalAlignment: Text.AlignHCenter
                                Layout.fillWidth: true
                            }
                        }
                    }

                    Flickable {
                        visible: popupRoot.appStreams.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(340, streamCol.implicitHeight)
                        Layout.maximumHeight: 340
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
                                    id: streamDelegate
                                    required property var modelData
                                    required property int index
                                    readonly property bool muted: modelData?.audio?.muted ?? false
                                    readonly property real vol: modelData?.audio?.volume ?? 0
                                    readonly property bool isPlayback: modelData?.isSink ?? true
                                    readonly property color streamAccent: isPlayback ? theme.infoColor : theme.warningColor
                                    readonly property string appIconSource: popupRoot.resolveAppIcon(modelData)
                                    Layout.fillWidth: true
                                    implicitHeight: streamCard.implicitHeight
                                    opacity: popupRoot.activeTab === 1 ? 1.0 : 0.0
                                    transform: Translate {
                                        y: popupRoot.activeTab === 1 ? 0 : 8
                                        Behavior on y {
                                            NumberAnimation {
                                                duration: Math.min(350, 160 + streamDelegate.index * 30)
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                    }
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Math.min(320, 140 + streamDelegate.index * 25)
                                            easing.type: Easing.OutCubic
                                        }
                                    }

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
                                            Rectangle {
                                                width: 30
                                                height: 30
                                                radius: 15
                                                color: muted ? theme.errorColor : theme.primaryColor
                                                scale: appIconMouse.pressed ? 0.90 : 1.0
                                                Behavior on color { ColorAnimation { duration: 150 } }
                                                Behavior on scale { SpringAnimation { spring: 2.5; damping: 0.25 } }

                                                Image {
                                                    id: appIconImg
                                                    anchors.centerIn: parent
                                                    width: 18
                                                    height: 18
                                                    source: streamDelegate.appIconSource
                                                    sourceSize: Qt.size(36, 36)
                                                    smooth: true
                                                    mipmap: true
                                                    opacity: muted ? 0.45 : 1.0
                                                    visible: streamDelegate.appIconSource !== "" && status === Image.Ready
                                                }
                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: !appIconImg.visible
                                                    text: muted ? "\uf6a9" : (isPlayback ? "\uf001" : "\uf130")
                                                    color: muted ? "#FFFFFF" : streamAccent
                                                    font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                                    font.styleName: "Solid"
                                                    font.pixelSize: 12
                                                }
                                                Rectangle {
                                                    visible: appIconImg.visible && muted
                                                    anchors.right: parent.right
                                                    anchors.bottom: parent.bottom
                                                    width: 13
                                                    height: 13
                                                    radius: 6.5
                                                    color: theme.errorColor
                                                    border.width: 1
                                                    border.color: theme.secondaryColor
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "\uf6a9"
                                                        color: "#FFFFFF"
                                                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                                        font.styleName: "Solid"
                                                        font.pixelSize: 7
                                                    }
                                                }
                                                MouseArea {
                                                    id: appIconMouse
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: popupRoot.toggleMuteRequested(modelData)
                                                }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1
                                                Text {
                                                    text: popupRoot.nodeLabel(modelData, "Application")
                                                    color: theme.textColor
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }
                                                Text {
                                                    text: popupRoot.streamSubtitle(modelData)
                                                    color: theme.secondaryTextColor
                                                    font.pixelSize: 10
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }
                                            }
                                            Text {
                                                text: muted ? "Muted" : Math.round(vol * 100) + "%"
                                                color: muted ? theme.errorColor : streamAccent
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                        }
                                        VolumeSlider {
                                            value: vol
                                            muted: muted
                                            accentColor: streamAccent
                                            onMoved: newVal => popupRoot.setVolumeRequested(modelData, newVal)
                                        }
                                    }
                                    Rectangle {
                                        anchors.fill: streamCard
                                        radius: streamCard.radius
                                        color: "transparent"
                                        border.color: muted ? Qt.rgba(theme.errorColor.r, theme.errorColor.g, theme.errorColor.b, 0.4) : "transparent"
                                        border.width: 1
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

