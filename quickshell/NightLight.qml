pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Night light through hyprsunset (4000 K while on).
Singleton {
    id: root
    property bool on: false
    readonly property int kelvin: 4000
    function toggle() {
        if (root.on) Quickshell.execDetached(["pkill", "-x", "hyprsunset"]);
        else Quickshell.execDetached(["hyprsunset", "-t", String(root.kelvin)]);
        root.on = !root.on;
    }
    Process {
        running: true
        command: ["pgrep", "-x", "hyprsunset"]
        onExited: code => root.on = code === 0
    }
}
