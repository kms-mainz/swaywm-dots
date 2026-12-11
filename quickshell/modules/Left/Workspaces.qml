import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects

import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.I3

import qs.components.EvolveUI.components as Components
import qs.modules

Item {
    id: root
    property bool shadowEnabled: true
    property bool backgroundVisible: true

    width: background.width
    height: background.height
    Datacontroller {
        id: dat
    }
    MultiEffect {
        source: background
        anchors.fill: background
        visible: root.shadowEnabled && root.backgroundVisible
        shadowColor: theme.shadowColor
        shadowBlur: theme.shadowBlur
        shadowHorizontalOffset: theme.shadowXOffset
        shadowVerticalOffset: theme.shadowYOffset
    }

    Rectangle {
        id: background
        height: rowLayout.implicitHeight + 2
        width: rowLayout.implicitWidth + 2
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton

            onWheel: (wheel) => {
                if (wheel.angleDelta.y > 0) {
                    I3.dispatch("workspace prev")
                } else if (wheel.angleDelta.y < 0) {
                    I3.dispatch("workspace next")
                }
            }
        }

        Rectangle {
            id: workspaceLayout
            anchors.centerIn: parent
            implicitWidth: rowLayout.implicitWidth + 3
            implicitHeight: rowLayout.implicitHeight + 2
            color: "transparent"

            Row {
                id: rowLayout
                anchors.centerIn: parent
                spacing: 1

                Repeater {
                    model: I3.workspaces

                    Rectangle {
                        required property var modelData
                        required property int index

                        visible: index < 11
                        width: 50
                        height: dat.barHeight
                        radius: 2
                        color: Qt.alpha(modelData.focused ? theme.primaryColor : theme.secondaryColor, 0.8)
                        border.color: theme.borderColor
                        Text {
                            anchors.centerIn: parent
                            text: modelData.name
                            color: modelData.active ? theme.defaultFocusColor : theme.textColor
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: I3.dispatch("workspace " + modelData.name)
                        }
                    }
                }
            }
        }
    }
}

