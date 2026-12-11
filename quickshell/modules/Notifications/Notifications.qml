import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Io
import Quickshell.Wayland

import QtQuick
import QtQuick.Layouts

import qs.modules
import qs.modules.Notifications

Scope {
    id: root
    Datacontroller {
        id: dat
    }

    NotificationServer {
        id: server
        bodySupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        actionIconsSupported: true

        onNotification: n => {
            console.log(`Notifications: ${n.summary} - ${n.body}`)
            n.tracked = true

            history.insert(0, {
                summary: n.summary,
                body: n.body,
                appName: n.appName,
                time: Qt.formatDateTime( new Date(), "HH:mm AP dd-MMM-yy" )
            });
            n.closed.connect((reason) => {
                switch (reason) {
                    case NotificationCloseReason.Expired:
                        console.log(`Notifications id: ${n.id} timeout`);
                        break;
                    case NotificationCloseReason.Dismissed:
                        console.log(`Notifications id: ${n.id} dismissed`);
                        break;
                    default: 
                        console.log(`Notification id: ${n.id} removed`);
                }
                if (n.tracked) {
                    n.tracked = false;
                }
            });
            switch (n.urgency) {
                case NotificationUrgency.Critical:
                    console.log(`Critical: ${n.summary} - ${n.body} - ${n.appName}`);
                    break;
                case NotificationUrgency.Low: 
                    console.log(`Low: ${n.summary} - ${n.body} - ${n.appName}`);
                    break;
                default:
                    console.log(`Notif: ${n.summary} - ${n.body} - ${n.appName}`);
                    break;
            }
        }
    }
    ListModel {
        id: history
    }
    IpcHandler {
        id: ipc
        target: "notifications"
        function toggle() : void { dat.centerOpen =! dat.centerOpen }
        function show() : void { dat.centerOpen = true }
        function close() : void { dat.centerOpen = false }
    }

    Notif {
        server: server
        dat: dat
        visible: dat.centerOpen
    }
    NotifCenter {
        visible: dat.centerOpen
        historyModel: history
        dat: dat
        onCloseRequested: ipc.close()
        onClearRequested: {
            history.clear()
            for (let i = server.trackedNotifications.length - 1; i >= 0; i--) {
                server.trackedNotifications[i].dismiss()
            }
        }
    }
}


