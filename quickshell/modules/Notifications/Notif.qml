import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland

PanelWindow {
    id: notifWindow

    required property var server
    required property var dat

    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        right: true
    }
    margins {
        top: (dat?.barHeight ?? 36) + 10
        right: 12
    }

    color: "transparent"
    implicitWidth: 340
    implicitHeight: 600

    // Click-through everywhere except actual notification cards
    mask: Region {
        item: column
    }

    ColumnLayout {
        id: column
        width: notifWindow.width
        spacing: 8

        Repeater {
            model: notifWindow.server.trackedNotifications

            delegate: Rectangle {
                id: card
                required property Notification modelData

                readonly property bool isCritical: modelData.urgency === NotificationUrgency.Critical

                Layout.fillWidth: true
                implicitHeight: cardCol.implicitHeight + 20
                radius: theme.largeBorderRadius
                color: theme.primaryColor
                border.color: isCritical ? theme.errorColor : theme.borderColor
                border.width: isCritical ? 2 : 1

                Timer {
                    running: !card.isCritical
                    interval: 5000
                    onTriggered: card.modelData.dismiss()
                }

                ColumnLayout {
                    id: cardCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            Layout.fillWidth: true
                            text: card.modelData.appName || "Notification"
                            color: card.isCritical ? theme.errorColor : theme.focusColor
                            font.pixelSize: 11
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "\uf00d"
                            color: closeMouse.containsMouse ? theme.errorColor : theme.secondaryTextColor
                            font.family: "Font Awesome 6 Free"
                            font.pixelSize: 12

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: card.modelData.dismiss()
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: card.modelData.summary
                        color: theme.textColor
                        font.pixelSize: 13
                        font.bold: true
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: card.modelData.body
                        color: theme.secondaryTextColor
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    z: -1
                    onClicked: card.modelData.dismiss()
                }
            }
        }
    }
}

