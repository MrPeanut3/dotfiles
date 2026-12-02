pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Where the mouse is, over windows too (the wallpaper itself only hears the mouse on bare desktop). Read by data/cursor.py, which
// runs only while the wallpaper follows the mouse.
Singleton {
    id: root
    property point pos: Qt.point(-100000, -100000)     // layout pixels; far off = not read yet

    Process {
        id: reader
        running: Effects.mouseOn
        command: ["python3", Quickshell.shellPath("data/cursor.py")]
        stdout: SplitParser { onRead: line => { const w = line.split(" "); root.pos = Qt.point(Number(w[0]), Number(w[1])); } }
    }
}
