import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import qs.components.EvolveUI.components as Components

Scope {
    id: osdScope

    // Current OSD display state
    property bool visibleState: false
    property string osdMode: "volume" // "volume" | "brightness" | "kbd" | "badge"
    property string osdIcon: "\uf028"
    property string osdLabel: ""
    property real osdValue: 0.0
    property bool osdHasBar: true
    property color osdAccent: theme.focusColor
    property bool initialized: false

    // Sysfs max values (reported by sysfsMonitor on startup)
    property int maxBrightness: 100
    property int maxKbdBrightness: 1

    // Native file-watch trigger (same pattern as Applauncher.qml, bypasses `qs ipc`)
    property bool triggerReady: false
    property string lastTriggerVal: ""
    property string lastTriggerKind: ""
    property double lastTriggerTime: 0

    // Audio tracking
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool sinkReady: (sink?.ready ?? false) && sink?.audio !== null && sink?.audio !== undefined
    readonly property bool sourceReady: (source?.ready ?? false) && source?.audio !== null && source?.audio !== undefined
    readonly property real sinkVol: sinkReady ? sink.audio.volume : 0
    readonly property int sinkPct: Math.round(sinkVol * 100)
    readonly property bool sinkMuted: sinkReady ? sink.audio.muted : false
    readonly property bool sourceMuted: sourceReady ? source.audio.muted : false

    property int lastSinkId: -1
    property int lastSinkPct: -1
    property bool lastSinkMuted: false
    property int lastSourceId: -1
    property bool lastSourceMuted: false

    PwObjectTracker {
        objects: {
            const list = []
            if (osdScope.sink) list.push(osdScope.sink)
            if (osdScope.source) list.push(osdScope.source)
            return list
        }
    }

    // === Display Helpers ===
    function showBarOsd(mode, icon, value, label, accent) {
        if (!initialized) return
        osdMode = mode
        osdIcon = icon
        osdValue = Math.max(0.0, Math.min(1.0, value))
        osdLabel = label
        osdAccent = accent
        osdHasBar = true
        visibleState = true
        hideTimer.restart()
    }

    function showBadgeOsd(icon, label, accent) {
        if (!initialized) return
        osdMode = "badge"
        osdIcon = icon
        osdLabel = label
        osdAccent = accent
        osdHasBar = false
        visibleState = true
        hideTimer.restart()
    }

    function showPowerProfile(profile) {
        const p = (profile ?? "").toLowerCase()
        if (p === "low-power" || p === "quiet" || p === "cool") {
            showBadgeOsd("\uf06c", p === "low-power" ? "Power Saver" : "Quiet Mode", theme.successColor)
        } else if (p === "performance" || p === "balanced-performance") {
            showBadgeOsd("\uf0e7", "Performance", theme.errorColor)
        } else if (p === "balanced") {
            showBadgeOsd("\uf24e", "Balanced", theme.focusColor)
        } else if (p !== "") {
            showBadgeOsd("\uf24e", profile, theme.focusColor)
        }
    }

    function isRecentTrigger(kind) {
        return lastTriggerKind === kind && (Date.now() - lastTriggerTime) < 400
    }

    // === Trigger File Handler ===
    // Format: <nonce>|<kind>|<value>    (or <nonce>|badge|<icon>|<label>)
    function handleTriggerLine(raw) {
        const line = raw.trim()
        if (!line) return
        const parts = line.split("|")
        if (parts.length < 2) return

        const kind = parts[1].toLowerCase()
        const val = parts[2] ?? ""
        const on = val === "1" || val === "on" || val === "true"

        lastTriggerKind = kind
        lastTriggerTime = Date.now()

        if (kind === "brightness") {
            const p = parseInt(val, 10)
            if (Number.isFinite(p)) {
                const clamped = Math.max(0, Math.min(100, p))
                showBarOsd("brightness", "\uf185", clamped / 100.0, clamped + "%", theme.warningColor)
            }
        } else if (kind === "kbd") {
            const p = parseInt(val, 10)
            if (Number.isFinite(p)) {
                const clamped = Math.max(0, Math.min(100, p))
                showBarOsd("kbd", "\uf11c", clamped / 100.0, clamped === 0 ? "Off" : (clamped + "%"),
                           clamped === 0 ? theme.secondaryTextColor : theme.warningColor)
            }
        } else if (kind === "capslock" || kind === "caps") {
            showBadgeOsd("\uf062", on ? "Caps Lock On" : "Caps Lock Off",
                         on ? theme.focusColor : theme.secondaryTextColor)
        } else if (kind === "numlock" || kind === "num") {
            showBadgeOsd("\uf292", on ? "Num Lock On" : "Num Lock Off",
                         on ? theme.focusColor : theme.secondaryTextColor)
        } else if (kind === "scrolllock" || kind === "scroll") {
            showBadgeOsd("\uf07d", on ? "Scroll Lock On" : "Scroll Lock Off",
                         on ? theme.focusColor : theme.secondaryTextColor)
        } else if (kind === "fnlock" || kind === "fn") {
            showBadgeOsd(on ? "\uf023" : "\uf09c", on ? "Fn Lock On" : "Fn Lock Off",
                         on ? theme.focusColor : theme.secondaryTextColor)
        } else if (kind === "touchpad") {
            showBadgeOsd("\uf245", on ? "Touchpad On" : "Touchpad Off",
                         on ? theme.focusColor : theme.errorColor)
        } else if (kind === "airplane" || kind === "rfkill") {
            showBadgeOsd(on ? "\uf072" : "\uf1eb", on ? "Airplane Mode" : "Wireless On",
                         on ? theme.warningColor : theme.successColor)
        } else if (kind === "profile" || kind === "prof") {
            showPowerProfile(val)
        } else if (kind === "badge") {
            showBadgeOsd(parts[2] ?? "\uf05a", parts.slice(3).join("|"), theme.focusColor)
        }
    }

    FileView {
        id: triggerFile
        path: "/tmp/qs-osd-trigger"
        watchChanges: true
        printErrors: false

        onLoadFailed: setText("0")
        onSaved: {
            osdScope.lastTriggerVal = "0"
            osdScope.triggerReady = true
            // Re-arm watcher now that the file exists on disk
            watchChanges = false
            watchChanges = true
        }
        onFileChanged: reload()
        onLoaded: {
            const val = text().trim()
            if (!osdScope.triggerReady) {
                osdScope.lastTriggerVal = val
                osdScope.triggerReady = true
                return
            }
            if (val !== "" && val !== osdScope.lastTriggerVal) {
                osdScope.lastTriggerVal = val
                osdScope.handleTriggerLine(val)
            }
        }
    }

    // === Audio Triggers ===
    function handleSinkState() {
        if (!sinkReady) return
        const id = sink.id
        const pct = sinkPct
        const muted = sinkMuted

        if (lastSinkId === -1) {
            lastSinkId = id
            lastSinkPct = pct
            lastSinkMuted = muted
            return
        }

        const deviceChanged = id !== lastSinkId
        const valueChanged = pct !== lastSinkPct || muted !== lastSinkMuted
        lastSinkId = id
        lastSinkPct = pct
        lastSinkMuted = muted

        if (!deviceChanged && !valueChanged) return

        const icon = (muted || pct === 0) ? "\uf6a9"
                   : (pct <= 33 ? "\uf026" : (pct <= 66 ? "\uf027" : "\uf028"))
        const color = (muted || pct === 0) ? theme.errorColor
                    : (pct > 80 ? theme.warningColor : theme.focusColor)
        showBarOsd("volume", icon, muted ? 0 : sinkVol, muted ? "Mute" : (pct + "%"), color)
    }

    function handleSourceState() {
        if (!sourceReady) return
        const id = source.id
        const muted = sourceMuted

        if (lastSourceId === -1) {
            lastSourceId = id
            lastSourceMuted = muted
            return
        }

        const changed = (id === lastSourceId && muted !== lastSourceMuted)
        lastSourceId = id
        lastSourceMuted = muted

        if (!changed) return

        showBadgeOsd(
            muted ? "\uf131" : "\uf130",
            muted ? "Mic Muted" : "Mic Unmuted",
            muted ? theme.errorColor : theme.successColor
        )
    }

    onSinkReadyChanged: handleSinkState()
    onSinkPctChanged: handleSinkState()
    onSinkMutedChanged: handleSinkState()
    onSourceReadyChanged: handleSourceState()
    onSourceMutedChanged: handleSourceState()

    // === Optional Auto Sysfs Event Handler (deduped against triggerFile) ===
    function handleMonitorLine(raw) {
        const line = raw.trim()
        if (!line) return
        const parts = line.split("|")
        const kind = parts[0]

        if (kind === "MAX") {
            const blMax = parseInt(parts[1], 10)
            const kbdMax = parseInt(parts[2], 10)
            if (Number.isFinite(blMax) && blMax > 0) maxBrightness = blMax
            if (Number.isFinite(kbdMax) && kbdMax > 0) maxKbdBrightness = kbdMax
        } else if (kind === "BL" && !isRecentTrigger("brightness")) {
            const val = parseInt(parts[1], 10)
            if (!Number.isFinite(val) || maxBrightness <= 0) return
            const ratio = val / maxBrightness
            showBarOsd("brightness", "\uf185", ratio, Math.round(ratio * 100) + "%", theme.warningColor)
        } else if (kind === "KBD" && !isRecentTrigger("kbd")) {
            const val = parseInt(parts[1], 10)
            if (!Number.isFinite(val) || maxKbdBrightness <= 0) return
            const ratio = val / maxKbdBrightness
            const label = val === 0 ? "Off" : (Math.round(ratio * 100) + "%")
            showBarOsd("kbd", "\uf11c", ratio, label, val === 0 ? theme.secondaryTextColor : theme.warningColor)
        } else if (kind === "CAPS" && !isRecentTrigger("capslock") && !isRecentTrigger("caps")) {
            const on = parts[1] === "1"
            showBadgeOsd("\uf062", on ? "Caps Lock On" : "Caps Lock Off",
                         on ? theme.focusColor : theme.secondaryTextColor)
        } else if (kind === "NUM" && !isRecentTrigger("numlock") && !isRecentTrigger("num")) {
            const on = parts[1] === "1"
            showBadgeOsd("\uf292", on ? "Num Lock On" : "Num Lock Off",
                         on ? theme.focusColor : theme.secondaryTextColor)
        } else if (kind === "SCROLL" && !isRecentTrigger("scrolllock") && !isRecentTrigger("scroll")) {
            const on = parts[1] === "1"
            showBadgeOsd("\uf07d", on ? "Scroll Lock On" : "Scroll Lock Off",
                         on ? theme.focusColor : theme.secondaryTextColor)
        } else if (kind === "FN" && !isRecentTrigger("fnlock") && !isRecentTrigger("fn")) {
            const on = parts[1] === "1"
            showBadgeOsd(on ? "\uf023" : "\uf09c", on ? "Fn Lock On" : "Fn Lock Off",
                         on ? theme.focusColor : theme.secondaryTextColor)
        } else if (kind === "RF" && !isRecentTrigger("airplane") && !isRecentTrigger("rfkill")) {
            const on = parts[1] === "1"
            showBadgeOsd(on ? "\uf072" : "\uf1eb", on ? "Airplane Mode" : "Wireless On",
                         on ? theme.warningColor : theme.successColor)
        } else if (kind === "PROF" && !isRecentTrigger("profile") && !isRecentTrigger("prof")) {
            showPowerProfile(parts[1] ?? "")
        }
    }

    // Process {
    //     id: sysfsMonitor
    //     running: true
    //     command: ["sh", "-c", "$HOME/.config/quickshell/modules/Osd/osd-watch.sh"]
    //     onExited: monitorRestartTimer.restart()
    // }

    // Timer {
    //     id: monitorRestartTimer
    //     interval: 2000
    //     repeat: false
    //     onTriggered: sysfsMonitor.running = true
    // }

    Timer {
        id: initTimer
        interval: 600
        running: true
        repeat: false
        onTriggered: {
            osdScope.handleSinkState()
            osdScope.handleSourceState()
            osdScope.initialized = true
        }
    }

    Timer {
        id: hideTimer
        interval: 1600
        repeat: false
        onTriggered: osdScope.visibleState = false
    }

    // ==========================================
    // FLOATING WINDOWS-STYLE OSD PILL
    // ==========================================
    PanelWindow {
        id: osdWindow
        anchors.bottom: true
        margins.bottom: 64
        implicitWidth: 270
        implicitHeight: 76
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell:osd"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region {}
        visible: osdScope.visibleState || osdWrapper.opacity > 0.01

        Item {
            id: osdWrapper
            anchors.centerIn: parent
            width: osdCard.width
            height: osdCard.height

            opacity: osdScope.visibleState ? 1.0 : 0.0
            scale: osdScope.visibleState ? 1.0 : 0.90
            transform: Translate {
                y: osdScope.visibleState ? 0 : 12
                Behavior on y { SpringAnimation { spring: 3.0; damping: 0.28 } }
            }

            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on scale { SpringAnimation { spring: 3.0; damping: 0.28 } }

            Components.ECard {
                id: osdCard
                width: osdScope.osdHasBar ? 240 : 200
                cardColor: theme.primaryColor
                radius: height / 2
                padding: 12
                shadowEnabled: false

                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: osdScope.osdIcon
                        color: osdScope.osdAccent
                        font.family: typeof iconFont !== "undefined" ? iconFont.name : "Font Awesome 6 Free"
                        font.styleName: "Solid"
                        font.pixelSize: 14
                        Layout.preferredWidth: 18
                        horizontalAlignment: Text.AlignHCenter

                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    Rectangle {
                        visible: osdScope.osdHasBar
                        Layout.fillWidth: true
                        height: 6
                        radius: 3
                        color: Qt.rgba(theme.textColor.r, theme.textColor.g, theme.textColor.b, 0.14)

                        Rectangle {
                            height: parent.height
                            radius: parent.radius
                            width: parent.width * osdScope.osdValue
                            color: osdScope.osdAccent

                            Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 140 } }
                        }
                    }

                    Text {
                        text: osdScope.osdLabel
                        color: theme.textColor
                        font.pixelSize: 12
                        font.bold: true
                        Layout.fillWidth: !osdScope.osdHasBar
                        Layout.preferredWidth: osdScope.osdHasBar ? 36 : -1
                        horizontalAlignment: osdScope.osdHasBar ? Text.AlignRight : Text.AlignHCenter
                    }
                }
            }

            Rectangle {
                anchors.fill: osdCard
                radius: osdCard.radius
                color: "transparent"
                border.width: 1
                border.color: osdScope.osdMode === "volume" && osdScope.sinkMuted ? theme.errorColor : theme.borderColor
            }
        }
    }
}
