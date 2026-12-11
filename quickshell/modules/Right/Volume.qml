import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import qs.components.EvolveUI.components as Components
import qs.modules.Right

Components.EButton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property int volumePercent: Math.round(volume * 100)
    readonly property bool isMuted: sink?.audio?.muted ?? false

    // Filter PipeWire nodes into output devices, input devices, and active app streams
    readonly property var outputSinks: {
        const list = []
        if (Pipewire.nodes && Pipewire.nodes.values) {
            const nodes = Pipewire.nodes.values
            for (let i = 0; i < nodes.length; i++) {
                const n = nodes[i]
                if (n && !n.isStream && n.isSink && n.audio) list.push(n)
            }
        }
        return list
    }

    readonly property var inputSources: {
        const list = []
        if (Pipewire.nodes && Pipewire.nodes.values) {
            const nodes = Pipewire.nodes.values
            for (let i = 0; i < nodes.length; i++) {
                const n = nodes[i]
                if (n && !n.isStream && !n.isSink && n.audio) list.push(n)
            }
        }
        return list
    }

    readonly property var appStreams: {
        const list = []
        if (Pipewire.nodes && Pipewire.nodes.values) {
            const nodes = Pipewire.nodes.values
            for (let i = 0; i < nodes.length; i++) {
                const n = nodes[i]
                if (n && n.isStream && n.isSink && n.audio) list.push(n)
            }
        }
        return list
    }

    // Track all audio nodes so .audio.volume and .audio.muted stay bound and reactive
    readonly property var allTrackedNodes: {
        const list = []
        if (sink) list.push(sink)
        if (source && list.indexOf(source) === -1) list.push(source)
        for (const n of outputSinks) if (list.indexOf(n) === -1) list.push(n)
        for (const n of inputSources) if (list.indexOf(n) === -1) list.push(n)
        for (const n of appStreams) if (list.indexOf(n) === -1) list.push(n)
        return list
    }

    PwObjectTracker {
        objects: root.allTrackedNodes
    }
    
    function setNodeVolume(node, newVol) {
        if (!node || !node.ready || !node.audio) return
        const clamped = Math.max(0.0, Math.min(1.0, newVol))
        node.audio.volume = clamped
    }

    function toggleNodeMute(node) {
        if (!node || !node.ready || !node.audio) return
        node.audio.muted = !node.audio.muted
    }

    readonly property string activeSinkShortName: {
        if (!sink) return ""
        const raw = sink.nickname || sink.description || sink.name || ""
        return raw.length > 16 ? raw.slice(0, 15) + "…" : raw
    }

    readonly property color statusColor: {
        if (isMuted || volumePercent === 0) return theme.errorColor
        if (volumePercent > 80) return theme.warningColor
        return theme.focusColor
    }

    // === EButton styling ===
    size: "xs"
    radius: height / 2
    shadowEnabled: false
    containerColor: popup.isOpen ? theme.secondaryColor : theme.primaryColor
    hoverColor: theme.secondaryColor
    iconColor: statusColor
    textColor: isMuted ? theme.secondaryTextColor : theme.textColor
    iconCharacter: {
        if (isMuted || volumePercent === 0) return "\uf6a9" // volume-xmark
        if (volumePercent <= 33) return "\uf026"            // volume-off
        if (volumePercent <= 66) return "\uf027"            // volume-low
        return "\uf028"                                      // volume-high
    }
    text: {
        const base = isMuted ? "Muted" : (volumePercent + "%")
        return (hoverHandler.hovered && activeSinkShortName !== "")
               ? (base + " • " + activeSinkShortName)
               : base
    }

    Layout.preferredHeight: implicitHeight
    Layout.preferredWidth: implicitWidth

    onClicked: popup.isOpen = !popup.isOpen

    // Passive hover detector
    HoverHandler {
        id: hoverHandler
    }

    // Scroll wheel adjusts master volume directly from the bar
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (!root.sink || !root.sink.ready || !root.sink.audio) return
            const delta = event.angleDelta.y > 0 ? 0.05 : -0.05
            if (delta > 0 && root.isMuted) root.sink.audio.muted = false
            root.setNodeVolume(root.sink, root.volume + delta)
        }
    }

    // Right-click or middle-click toggles mute
    TapHandler {
        acceptedButtons: Qt.MiddleButton | Qt.RightButton
        onTapped: root.toggleNodeMute(root.sink)
    }

    // Status border overlay
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        border.width: 1
        border.color: root.isMuted
                      ? theme.errorColor
                      : (popup.isOpen ? theme.focusColor : theme.borderColor)
        z: 10

        Behavior on border.color {
            ColorAnimation { duration: 200; easing.type: Easing.OutQuad }
        }
    }

    VolumePopup {
        id: popup
        anchorItem: root
        sink: root.sink
        source: root.source
        outputSinks: root.outputSinks
        inputSources: root.inputSources
        appStreams: root.appStreams
        onSetVolumeRequested: (node, vol) => root.setNodeVolume(node, vol)
        onToggleMuteRequested: (node) => root.toggleNodeMute(node)
    }
}
