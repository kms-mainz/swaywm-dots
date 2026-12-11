import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.modules

PanelWindow {
    id: centerWindow

    required property var historyModel
    required property var dat
    signal clearRequested()
    signal closeRequested()

    anchors {
        top: true
        right: true
    }
    Datacontroller {
        id: dat
    }
    margins {
        top: dat.barHeight + 8
        right: 12
    }

    implicitWidth: 360
    implicitHeight: Math.min(500, Math.max(140, centerCol.implicitHeight + 24))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    Rectangle {
        anchors.fill: parent
        radius: theme.largeBorderRadius
        color: theme.primaryColor
        border.color: theme.borderColor
        border.width: 1
        clip: true

        ColumnLayout {
            id: centerCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // Header
            RowLayout {
                Layout.fillWidth: true

                Text {
                    Layout.fillWidth: true
                    text: "Notifications (" + centerWindow.historyModel.count + ")"
                    color: theme.textColor
                    font.pixelSize: 14
                    font.bold: true
                }

                // Clear All Button
                Rectangle {
                    visible: centerWindow.historyModel.count > 0
                    implicitWidth: clearTxt.implicitWidth + 14
                    implicitHeight: 24
                    radius: 12
                    color: clearMouse.containsMouse ? theme.secondaryColor : "transparent"
                    border.color: theme.borderColor
                    border.width: 1

                    Text {
                        id: clearTxt
                        anchors.centerIn: parent
                        text: "Clear"
                        color: theme.errorColor
                        font.pixelSize: 11
                        font.bold: true
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: centerWindow.clearRequested()
                    }
                }
            }

            // Empty State
            Text {
                visible: centerWindow.historyModel.count === 0
                Layout.fillWidth: true
                Layout.preferredHeight: 70
                text: "No notifications yet"
                color: theme.secondaryTextColor
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: 12
            }

            // History List
            ListView {
                visible: centerWindow.historyModel.count > 0
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(400, contentHeight)
                clip: true
                spacing: 6
                model: centerWindow.historyModel

                delegate: Rectangle {
                    width: ListView.view.width
                    implicitHeight: histCol.implicitHeight + 16
                    radius: theme.borderRadius
                    color: theme.secondaryColor

                    ColumnLayout {
                        id: histCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: model.appName || "App"
                                color: theme.focusColor
                                font.pixelSize: 11
                                font.bold: true
                            }
                            Text {
                                text: model.time
                                color: theme.secondaryTextColor
                                font.pixelSize: 10
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: model.summary
                            color: theme.textColor
                            font.pixelSize: 12
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: model.body !== ""
                            text: model.body
                            color: theme.secondaryTextColor
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }
    }
}

