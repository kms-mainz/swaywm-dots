import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.components.EvolveUI.components as Components

PanelWindow {
    id: root

    property bool isOpen: false
    property string terminal: "foot" // used for .desktop apps with Terminal=true

    function open() {
        isOpen = true
    }

    function close() {
        isOpen = false
    }

    function toggle() {
        isOpen = !isOpen
    }

    function launchEntry(entry) {
        if (!entry) return
        if (entry.runInTerminal) {
            Quickshell.execDetached([root.terminal, "-e", ...entry.command])
        } else {
            entry.execute()
        }
        root.close()
    }

    function launchCurrent() {
        if (appList.count > 0 && appList.currentIndex >= 0) {
            launchEntry(filteredApps[appList.currentIndex])
        }
    }

    // Native file-watch trigger (bypasses `qs ipc`)
    property bool triggerReady: false
    property string lastTriggerVal: ""
    property double lastTriggerTime: 0

    FileView {
        id: triggerFile
        path: "/tmp/qs-launcher-trigger"
        watchChanges: true
        printErrors: false

        onLoadFailed: setText("0")
        onSaved: {
            root.lastTriggerVal = "0"
            root.triggerReady = true
            // Re-arm watcher now that the file exists on disk
            watchChanges = false
            watchChanges = true
        }
        onFileChanged: reload()
        onLoaded: {
            const val = text().trim()
            if (!root.triggerReady) {
                root.lastTriggerVal = val
                root.triggerReady = true
                return
            }
            const now = Date.now()
            if (val !== "" && val !== root.lastTriggerVal && (now - root.lastTriggerTime) > 120) {
                root.lastTriggerVal = val
                root.lastTriggerTime = now
                root.toggle()
            }
        }
    }

    // Filter & rank desktop entries
    readonly property var filteredApps: {
        const q = searchInput.text.trim().toLowerCase()
        const all = DesktopEntries.applications.values
        const items = []

        for (let i = 0; i < all.length; i++) {
            const app = all[i]
            if (!app || app.noDisplay) continue

            const name = (app.name || "").toLowerCase()
            const generic = (app.genericName || "").toLowerCase()
            const comment = (app.comment || "").toLowerCase()

            if (q === "") {
                items.push({ app: app, score: 0 })
            } else {
                let score = -1
                if (name.startsWith(q)) score = 3
                else if (name.includes(q)) score = 2
                else if (generic.includes(q) || comment.includes(q)) score = 1

                if (score > 0) items.push({ app: app, score: score })
            }
        }

        items.sort((a, b) => {
            if (a.score !== b.score) return b.score - a.score
            return (a.app.name || "").localeCompare(b.app.name || "")
        })

        return items.map(x => x.app)
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-launcher"
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    visible: isOpen || cardContainer.opacity > 0.01

    onIsOpenChanged: {
        if (isOpen) {
            searchInput.text = ""
            appList.currentIndex = 0
            Qt.callLater(() => {
                if (root.isOpen) searchInput.forceActiveFocus()
            })
        }
    }

    // Dimmed backdrop; clicking outside closes the launcher
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, root.isOpen ? 0.45 : 0.0)

        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutQuad } }

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    // Click blocker under the card so clicking card padding doesn't close it
    MouseArea {
        anchors.fill: cardContainer
    }

    Components.ECard {
        id: cardContainer
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -40

        width: Math.min(540, parent.width - 40)
        cardColor: theme.primaryColor
        radius: theme.largeBorderRadius + 4
        padding: 16
        shadowEnabled: false

        opacity: root.isOpen ? 1.0 : 0.0
        scale: root.isOpen ? 1.0 : 0.94

        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }

        // Search Box
        Components.ECard {
            Layout.fillWidth: true
            cardColor: theme.secondaryColor
            radius: theme.borderRadius + 4
            padding: 12
            shadowEnabled: false

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "\uf002" // magnifying-glass
                    color: searchInput.activeFocus ? theme.focusColor : theme.secondaryTextColor
                    font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                    font.styleName: "Solid"
                    font.pixelSize: 14

                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                Item {
                    Layout.fillWidth: true
                    implicitHeight: 24

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Search applications..."
                        color: theme.secondaryTextColor
                        font.pixelSize: 14
                        visible: searchInput.text === ""
                    }

                    TextInput {
                        id: searchInput
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        color: theme.textColor
                        selectionColor: theme.focusColor
                        font.pixelSize: 14
                        clip: true

                        onTextChanged: appList.currentIndex = 0

                        Keys.onEscapePressed: root.close()
                        Keys.onReturnPressed: root.launchCurrent()
                        Keys.onEnterPressed: root.launchCurrent()
                        Keys.onDownPressed: {
                            if (appList.count > 0) {
                                appList.currentIndex = (appList.currentIndex + 1) % appList.count
                            }
                        }
                        Keys.onUpPressed: {
                            if (appList.count > 0) {
                                appList.currentIndex = (appList.currentIndex - 1 + appList.count) % appList.count
                            }
                        }
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Tab || (event.modifiers & Qt.ControlModifier && (event.key === Qt.Key_N || event.key === Qt.Key_J))) {
                                if (appList.count > 0) appList.currentIndex = (appList.currentIndex + 1) % appList.count
                                event.accepted = true
                            } else if (event.key === Qt.Key_Backtab || (event.modifiers & Qt.ControlModifier && (event.key === Qt.Key_P || event.key === Qt.Key_K))) {
                                if (appList.count > 0) appList.currentIndex = (appList.currentIndex - 1 + appList.count) % appList.count
                                event.accepted = true
                            }
                        }
                    }
                }

                Components.EButton {
                    visible: searchInput.text !== ""
                    size: "xs"
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: 12
                    shadowEnabled: false
                    text: ""
                    iconCharacter: "\uf00d" // xmark
                    containerColor: theme.primaryColor
                    hoverColor: Qt.lighter(theme.secondaryColor, 1.2)
                    iconColor: theme.secondaryTextColor
                    onClicked: {
                        searchInput.text = ""
                        searchInput.forceActiveFocus()
                    }
                }
            }
        }

        // Empty state
        Text {
            visible: appList.count === 0
            Layout.fillWidth: true
            Layout.topMargin: 18
            Layout.bottomMargin: 18
            horizontalAlignment: Text.AlignHCenter
            text: "No matching applications"
            color: theme.secondaryTextColor
            font.pixelSize: 13
        }

        // Application List
        ListView {
            id: appList
            visible: count > 0
            Layout.fillWidth: true
            Layout.topMargin: 6
            Layout.preferredHeight: Math.min(360, contentHeight)
            Layout.maximumHeight: 360
            spacing: 6
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 120

            onCurrentIndexChanged: {
                if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
            }

            model: ScriptModel {
                values: root.filteredApps
            }

            delegate: Item {
                id: appDelegate
                required property var modelData
                required property int index

                readonly property bool isCurrent: ListView.isCurrentItem
                readonly property string iconSource: modelData && modelData.icon
                                                     ? Quickshell.iconPath(modelData.icon, true)
                                                     : ""

                width: appList.width
                height: rowCard.implicitHeight

                Components.ECard {
                    id: rowCard
                    width: parent.width
                    radius: theme.borderRadius + 2
                    padding: 10
                    shadowEnabled: false
                    cardColor: isCurrent
                               ? Qt.rgba(theme.focusColor.r, theme.focusColor.g, theme.focusColor.b, 0.18)
                               : (rowMouse.containsMouse ? theme.secondaryColor : "transparent")

                    Behavior on cardColor { ColorAnimation { duration: 100 } }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Item {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32

                            IconImage {
                                anchors.fill: parent
                                implicitSize: 32
                                source: appDelegate.iconSource
                                visible: appDelegate.iconSource !== ""
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: theme.secondaryColor
                                visible: appDelegate.iconSource === ""

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf12e"
                                    color: theme.focusColor
                                    font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                                    font.styleName: "Solid"
                                    font.pixelSize: 14
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: appDelegate.modelData.name || "Unknown"
                                color: theme.textColor
                                font.pixelSize: 13
                                font.bold: isCurrent
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                readonly property string desc: appDelegate.modelData.genericName
                                                               || appDelegate.modelData.comment
                                                               || ""
                                visible: desc !== ""
                                text: desc
                                color: theme.secondaryTextColor
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Text {
                            visible: isCurrent
                            text: "↵"
                            color: theme.focusColor
                            font.pixelSize: 13
                            font.bold: true
                        }
                    }
                }

                Rectangle {
                    anchors.fill: rowCard
                    radius: rowCard.radius
                    color: "transparent"
                    border.width: 1
                    border.color: isCurrent ? theme.focusColor : "transparent"
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: rowCard
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: appList.currentIndex = appDelegate.index
                    onClicked: root.launchEntry(appDelegate.modelData)
                }
            }
        }
    }

    // Outer card border
    Rectangle {
        anchors.fill: cardContainer
        radius: cardContainer.radius
        color: "transparent"
        border.width: 1
        border.color: theme.borderColor
        opacity: cardContainer.opacity
        scale: cardContainer.scale
    }
}
