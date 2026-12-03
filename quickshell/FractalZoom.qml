pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// How far the live fractal wallpaper is zoomed out (Super+Shift+scroll), SEPARATELY for each monitor: a notch zooms the monitor that
// has the focus (the one under the mouse). A level is the natural log of the view's span: 0 = as made, each notch adds `step`; the
// renderer blends octaves of the world, so there is no limit where it turns to static (cap 20: about 5*10^8). It stays until you zoom
// back in (scroll the other way) or reset (Super+Shift+0). A deep zoom wallpaper also goes below 0: scrolling in dives (see range()).
//
// Smooth, in two parts:
//  - Motion: each level follows its target as a critically damped spring, integrated exactly every frame, so the speed never jumps
//    however unevenly the notches arrive.
//  - Input: the key binds append a word (out / in / reset, optionally followed by a monitor name) to $XDG_RUNTIME_DIR/hc-fzoom (a shell
//    `echo`, a few ms) and this singleton follows that file. A `qs ipc call` per notch cost a whole Qt process. IPC still works.
Singleton {
    id: root
    readonly property real step: 0.45
    readonly property real max: 20
    readonly property real omega: 8           // spring stiffness: settles in about half a second
    property var state: ({})                  // monitor -> { target, level, vel }
    property var levels: ({})                 // monitor -> level, replaced on every change so bindings follow
    property bool moving: false

    signal notched(string name)               // one scroll in or out
    signal homed(string name)                  // reset: an endless deep zoom goes back to its starting place too
    function levelOf(name) { return levels[name] || 0; }
    function focused() { return Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""; }
    function at(name) { if (!state[name]) state[name] = { target: 0, level: 0, vel: 0, lo: 0, hi: max }; return state[name]; }
    // how far this monitor's wallpaper can be zoomed: 0 .. max, except a deep zoom, which goes in (negative) as well
    function range(name, lo, hi) {
        const s = at(name);
        s.lo = lo; s.hi = hi;
        s.target = Math.max(lo, Math.min(hi, s.target));
        s.level = Math.max(lo, Math.min(hi, s.level));
        publish();
    }
    function move(what, name) {
        const s = at(name || focused());
        if (what === "out" || what === "in") root.notched(name || focused());
        if (what === "out") s.target = Math.min(s.hi, s.target + step);
        else if (what === "in") s.target = Math.max(s.lo, s.target - step);
        else if (what === "reset") { s.target = 0; root.homed(name || focused()); }
        else return;
        moving = true;
    }
    // a slider: go to this level (within the range)
    function setTo(name, level) { const s = at(name); s.target = Math.max(s.lo, Math.min(s.hi, level)); moving = true; }
    function publish() {
        const l = {};
        for (const n in state) l[n] = state[n].level;
        levels = l;
    }
    // a new wallpaper starts at home (the preview shows home), at once: no glide, the old picture has faded out by then
    function snap(name) { const s = at(name); s.target = 0; s.level = 0; s.vel = 0; publish(); }
    function describe(name) { const s = at(name || focused()); return s.level.toFixed(4) + " " + s.target.toFixed(4) + " " + s.vel.toFixed(4); }

    FrameAnimation {
        running: root.moving
        onTriggered: {
            const dt = Math.min(frameTime, 0.05), w = root.omega, e = Math.exp(-w * dt);
            let busy = false;
            for (const n in root.state) {
                const s = root.state[n];
                const x = s.level - s.target, t = s.vel + w * x;
                let nx = (x + t * dt) * e, nv = (s.vel - w * t * dt) * e;
                if (Math.abs(nx) < 0.0003 && Math.abs(nv) < 0.0003) { nx = 0; nv = 0; } else busy = true;
                s.level = Math.max(s.lo, Math.min(s.hi, s.target + nx));
                s.vel = nv;
            }
            root.publish();
            root.moving = busy;
        }
    }

    // the notch channel: the file is emptied when the shell starts, then followed
    Process {
        running: true
        command: ["sh", "-c", "f=\"${XDG_RUNTIME_DIR:-/tmp}/hc-fzoom\"; : > \"$f\"; exec tail -n0 -F \"$f\""]
        stdout: SplitParser { onRead: line => { const w = line.trim().split(/\s+/); root.move(w[0], w[1] || ""); } }
    }
}
