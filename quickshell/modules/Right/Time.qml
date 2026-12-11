import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects

Item {
    id: root
    implicitHeight: background.implicitHeight
    implicitWidth: background.implicitWidth
    property color faceColor: theme.secondaryColor
    property color textColor: theme.textColor
    property color accentColor: theme.focusColor
    property bool backgroundVisible: true
    property bool shadowEnabled: true
    property color shadowColor: theme.shadowColor
    property bool is24Hour: false
    property bool showSeconds: false
    property date now: new Date()
    function pad2(n) { return (n < 10 ? "0" : "") + n }
    function hourStr(d) {
        let h = d.getHours()
        if (!is24Hour) {
            h = h % 12
            if (h === 0) h = 12
        }
        return pad2(h)
    }
    function minuteStr(d) {
        let m = pad2(d.getMinutes())
        if (!is24Hour) {
            let period = d.getHours() >= 12 ? " PM" : " AM"
            return m + period
        }
    return m
    }
    function secondStr(d) { return pad2(d.getSeconds()) }
    function weekdayZh(d) { return ["Sun", "Mon","Tue","Wed","Thu","Fri","Sat"][d.getDay()] }
    
    readonly property string dateLine: weekdayZh(now) + " " 
                                        + now.getDate() + " " 
                                        + (now.getMonth()+1) + " " 
                                        + now.getFullYear()
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }
    MultiEffect {
        source: background
        anchors.fill: background
        visible: root.shadowEnabled && root.backgroundVisible
        shadowColor: root.shadowColor
        shadowBlur: theme.shadowBlur
        shadowHorizontalOffset: theme.shadowXOffset
        shadowVerticalOffset: theme.shadowYOffset
    }
    Rectangle {
        id: background
        anchors.fill: parent
        radius: theme.borderRadius
        color: Qt.alpha(root.faceColor, 0.8)
        visible: root.backgroundVisible
        antialiasing: true
        implicitWidth: timeCol.implicitWidth + 9
        implicitHeight: timeCol.implicitHeight + 8 
        Column {
            id: timeCol
            spacing: 1
            width: parent.width
            anchors.centerIn: parent
            Row {
                anchors.horizontalCenter: parent.horizontalCenter 
                Text {
                    text: hourStr(now)
                    color: root.accentColor
                    font.pixelSize: 12
                    font.bold: true
                    verticalAlignment: Text.AlignVCenter
                }
                Text {
                    text: " : "
                    color: root.accentColor
                    font.pixelSize: 12
                    font.bold: true
                    verticalAlignment: Text.AlignVCenter
                }
                Text {
                    text: minuteStr(now)
                    color: root.accentColor
                    font.pixelSize: 12
                    font.bold: true
                    verticalAlignment: Text.AlignVCenter
                }
                Text {
                    visible: showSeconds
                    text: " : " + secondStr(now)
                    color: theme.textColor
                    font.pixelSize: 11
                    font.bold: true
                    verticalAlignment: Text.AlignVCenter
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: dateLine
                color: theme.textColor
                font.pixelSize: 12
                verticalAlignment: Text.AlignVCenter
            }
            
        }
    }
    Connections {
        target: theme
        enabled: !!theme
        ignoreUnknownSignals: true
        function onIsDarkChanged() { background.color = root.faceColor }
        function onFocusColorChanged() {}
        function onTextColorChanged() {}
    }
}
