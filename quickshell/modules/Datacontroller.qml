import QtQuick

QtObject {
    id: root
    property bool isDark: true
    property bool backgroundVisible: true
    property bool shadowEnabled: true
   
    // Time
    property bool is24Hour: false
    property bool showSeconds: false

    // Weather
    property string weatherIcon: "\uf0c2"

    // Notifications
    property bool centerOpen: false
    property bool notifAnchorsBot: true
    property bool notifAnchorsLeft: false
    property bool notifAnchorsTop: false
    property bool notifAnchorsRight: true
    
    // Bar
    property var barHeight: 32
    property bool barAnchorsBot: false
    property bool barAnchorsTop: true
    property bool barAnchorsLeft: true
    property bool barAnchorsRight: true
}
