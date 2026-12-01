pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Where each monitor's view of the endless desktop is, from `hypr-canvas watch`:
// one line per change, "<monitor> <workspace> <x> <y> <zoom>;<monitor> ...". The offset is the canvas
// position of the screen's top-left corner (windows move the opposite way), so a wallpaper that moves
// with it, slower, shows parallax. Asks again a little later if the daemon isn't there (or is an old one without `watch`).
Singleton {
    id: root
    // { "DP-1": { x, y, zoom } }
    property var views: ({})
    function of(name) { return views[name] || { x: 0, y: 0, zoom: 1 }; }

    function parse(line) {
        const out = {};
        for (const part of line.split(";")) {
            const w = part.trim().split(" ");
            if (w.length < 5) continue;
            out[w[0]] = { x: parseFloat(w[2]) || 0, y: parseFloat(w[3]) || 0, zoom: parseFloat(w[4]) || 1 };
        }
        return out;
    }

    Process {
        id: proc
        running: true
        command: Desk.cmd.split(" ").concat(["watch"])
        stdout: SplitParser { onRead: line => { if (line.indexOf("error") !== 0) root.views = root.parse(line); } }
        onRunningChanged: if (!running) retry.start()
    }
    Timer { id: retry; interval: 3000; onTriggered: proc.running = true }
}
