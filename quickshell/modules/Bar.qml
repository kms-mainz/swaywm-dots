import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects

import qs.modules.Right
import qs.modules.Left
import qs.modules.Center
import qs.modules.Notifications
import qs.modules
import qs.modules.Osd
import qs.components.EvolveUI.components as Components


PanelWindow {
    id: root
    anchors {
        left: dat.barAnchorsLeft
        right: dat.barAnchorsRight
        bottom: dat.barAnchorsBot
        top: dat.barAnchorsTop
    }
    Datacontroller {
        id: dat
    }
    implicitHeight: dat.barHeight + 10
    color: "transparent"
    
    Rectangle {
        id: barBackground
        anchors.fill: parent
        color: Qt.alpha(theme.primaryColor, 0.8) 
        border.color: theme.borderColor  
        radius: theme.borderRadius
    }

    MultiEffect {
        source: barBackground
        anchors.fill: barBackground
        shadowEnabled: true
        shadowColor: theme.shadowColor  
        shadowBlur: theme.shadowBlur
        shadowHorizontalOffset: theme.shadowXOffset
        shadowVerticalOffset: theme.shadowYOffset
        z: -1
    }

    RowLayout {
        anchors.fill: parent 
        anchors.leftMargin: 10 
        anchors.rightMargin: 10
        spacing: 15
        
        ///////// Left ////////
        Row {
            Layout.alignment: Qt.AlignLeft
            Workspaces {}
        }

        ///////// Center ///////// 
        Row {
            Layout.fillWidth: true
        }
        ///////// Right ////////
        Row {
            Layout.alignment: Qt.AlignRight
            Systemtray {
                id: sysTray
                barWindow: root
            }
            Network {}
            Volume {}
            Battery {}
            Time {}
        }
    }
    Applauncher {}
    SystemOsd {}
}
