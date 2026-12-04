pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Every window on both desktops (from hyprctl), and where it is from its own screen.
// Each monitor has its own endless desktop. Positions are layout pixels: hypr-canvas pans by moving
// windows, so a window two screens to the right really sits at x + 2 × width.
Singleton {
    id: root
    property var items: []      // { address, cls, title, x, y, w, h, focusHistory, where, monitor }
    property var monitors: []   // { name, x, y, width, height, focused, workspace }
    property var focusedMon: ({ name: "", x: 0, y: 0, width: 1920, height: 1080 })

    function refresh() { if (!proc.running) proc.running = true; }

    // "HERE", "2 SCREENS RIGHT", "2 DOWN, 2 LEFT"
    function where(cx, cy, m) {
        const dx = Math.floor((cx - m.x) / m.width), dy = Math.floor((cy - m.y) / m.height);
        if (!dx && !dy) return "HERE";
        const n = v => Math.abs(v) + (Math.abs(v) === 1 ? " SCREEN " : " SCREENS ");
        if (!dy) return n(dx) + (dx > 0 ? "RIGHT" : "LEFT");
        if (!dx) return n(dy) + (dy > 0 ? "DOWN" : "UP");
        return Math.abs(dy) + (dy > 0 ? " DOWN, " : " UP, ") + Math.abs(dx) + (dx > 0 ? " RIGHT" : " LEFT");
    }

    // Hyprland 0.57 dispatches are Lua; Quickshell's Hyprland.dispatch doesn't get them through, hyprctl does
    function dispatch(expr) { Quickshell.execDetached(["hyprctl", "dispatch", expr]); }
    // A panel that held the keyboard (Alt+Tab, launcher, overview) hands focus back to the old window when it
    // closes, so focus a moment later, after it is gone. Then glide the view to it: the daemon doesn't follow
    // focus on its own (follow = false in hypr-canvas/config), only when you pick a window here.
    property string pendingFocus: ""
    function focus(address) { root.pendingFocus = address; focusLater.restart(); }
    Timer {
        id: focusLater; interval: 120
        onTriggered: {
            const addr = root.pendingFocus.replace(/[^0-9a-fx]/gi, "");
            Quickshell.execDetached(["sh", "-c", "hyprctl dispatch 'hl.dsp.focus({ window = \"address:" + addr + "\" })' >/dev/null && " + Desk.cmd + " center"]);
        }
    }

    Process {
        id: proc
        command: ["sh", "-c", "hyprctl -j monitors; echo '\x1e'; hyprctl -j clients; echo '\x1e'; " + Desk.cmd + " windows 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parts = text.split("\x1e");
                    root.monitors = JSON.parse(parts[0]).map(m => ({
                        name: m.name, x: m.x, y: m.y, focused: m.focused, workspace: m.activeWorkspace.id,
                        width: m.transform % 2 ? m.height : m.width, height: m.transform % 2 ? m.width : m.height
                    }));
                    const f = root.monitors.find(m => m.focused) || root.monitors[0];
                    if (f) root.focusedMon = f;
                    // hypr-canvas knows where off-screen windows really are (Hyprland keeps stale positions)
                    const placed = {};
                    for (const l of (parts[2] || "").trim().split("\n")) {
                        const f = l.trim().split(" ");
                        if (f.length >= 5) placed[f[0].replace("0x", "")] = [+f[1], +f[2]];
                    }
                    root.items = JSON.parse(parts[1]).filter(c => c.mapped && !c.hidden && c.workspace && c.workspace.id > 0).map(c => ({
                        address: c.address, cls: c.class || "", title: c.title || "",
                        x: (placed[c.address.replace("0x", "")] || c.at)[0], y: (placed[c.address.replace("0x", "")] || c.at)[1], w: c.size[0], h: c.size[1],
                        focusHistory: c.focusHistoryID, workspace: c.workspace.id, monitor: c.monitor,
                        where: ""
                    })).sort((a, b) => a.focusHistory - b.focusHistory);
                    for (const w of root.items) {
                        const m = root.monitors.find(m => m.workspace === w.workspace) || root.focusedMon;
                        const spot = root.where(w.x + w.w / 2, w.y + w.h / 2, m);
                        w.where = m.name === root.focusedMon.name ? spot : m.name + " · " + spot;
                    }
                    root.items = root.items.slice();
                } catch (e) { console.warn("windows:", e); }
            }
        }
    }

    // keep it fresh while something is open that shows windows
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (["openwindow", "closewindow", "movewindowv2", "windowtitlev2", "activewindowv2"].indexOf(e.name) >= 0
                && (Shell.open === "overview" || Shell.open === "launcher")) refresh.restart();
        }
    }
    Timer { id: refresh; interval: 50; onTriggered: root.refresh() }
}
