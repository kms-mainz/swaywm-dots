import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell
import Quickshell.Wayland
import qs.modules
import qs.modules.Center
import qs.modules.Notifications

import qs.components.EvolveUI.components as Components
import "."
ShellRoot {
    id: root 
    WlrLayershell.layer: WlrLayer.Bottom 
    Datacontroller {
        id: dat
    }
    Components.ETheme {
        id: theme
        isDark: dat.isDark
    }
    FontLoader {
        id: iconFont
        source: "components/EvolveUI/fonts/fontawesome-free-6.7.2-desktop/otfs/Font Awesome 6 Free-Solid-900.otf"
    }
    Bar {}
    Notifications {}
}
