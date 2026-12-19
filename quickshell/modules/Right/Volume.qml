import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import qs.components.EvolveUI.components as Components

Components.EButton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property int volumePercent: Math.round(volume * 100)
    readonly property bool isMuted: sink?.audio?.muted ?? false

    readonly property var outputSinks: {
        const list = []
        const nodes = Pipewire.nodes?.values
        if (nodes) {
            for (let i = 0; i < nodes.length; i++) {
                const n = nodes[i]
                if (n && !n.isStream && n.isSink && n.audio) list.push(n)
            }
        }
        return list
    }

    readonly property var inputSources: {
        const list = []
        const nodes = Pipewire.nodes?.values
        if (nodes) {
            for (let i = 0; i < nodes.length; i++) {
                const n = nodes[i]
                if (n && !n.isStream && !n.isSink && n.audio) list.push(n)
            }
        }
        return list
    }

    readonly property var appStreams: {
        const list = []
        const nodes = Pipewire.nodes?.values
        if (nodes) {
            for (let i = 0; i < nodes.length; i++) {
                const n = nodes[i]
                if (n && n.isStream && n.audio) list.push(n)
            }
        }
        return list
    }

    readonly property var allTrackedNodes: {
        const list = []
        const pushUnique = n => {
            if (n && list.indexOf(n) === -1) list.push(n)
        }
        pushUnique(sink)
        pushUnique(source)
        for (const n of outputSinks) pushUnique(n)
        for (const n of inputSources) pushUnique(n)
        for (const n of appStreams) pushUnique(n)
        return list
    }

    PwObjectTracker {
        objects: root.allTrackedNodes
    }

    function setNodeVolume(node, newVol) {
        if (!node || !node.ready || !node.audio) return
        const clamped = Math.max(0.0, Math.min(1.0, newVol))
        if (node.audio.muted && clamped > 0) node.audio.muted = false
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

    size: "xs"
    radius: height / 2
    shadowEnabled: false
    containerColor: popup.isOpen ? theme.secondaryColor : theme.primaryColor
    hoverColor: theme.secondaryColor
    iconColor: statusColor
    textColor: isMuted ? theme.secondaryTextColor : theme.textColor
    iconCharacter: {
        if (isMuted || volumePercent === 0) return "\uf6a9"
        if (volumePercent <= 33) return "\uf026"
        if (volumePercent <= 66) return "\uf027"
        return "\uf028"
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

    HoverHandler {
        id: hoverHandler
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (!root.sink || !root.sink.ready || !root.sink.audio) return
            const delta = event.angleDelta.y > 0 ? 0.05 : -0.05
            root.setNodeVolume(root.sink, root.volume + delta)
        }
    }

    TapHandler {
        acceptedButtons: Qt.MiddleButton | Qt.RightButton
        onTapped: root.toggleNodeMute(root.sink)
    }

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

