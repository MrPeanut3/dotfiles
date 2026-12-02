pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// How far the live fractal wallpaper is zoomed out (Super+Shift+scroll). `level` is the natural log of the view's span: 0 = as made,
// each notch adds `step`; the renderer blends octaves of the world, so there is no limit where it turns to static (cap 20: about 5*10^8).
// It stays until you zoom back in (scroll the other way) or reset (Super+Shift+0).
//
// Smooth, in two parts:
//  - Motion: `level` follows `target` as a critically damped spring, integrated exactly every frame. A notch moves the target; the speed
//    never jumps (a plain exponential glide kicks the speed at every notch and stopped and started when notches came unevenly; a
//    Behavior restarted on each notch). The same spring is used however fast or slowly the notches arrive.
//  - Input: the key binds append a word to $XDG_RUNTIME_DIR/hc-fzoom (a shell `echo`, a few ms) and this singleton reads that file as it
//    grows. Calling `qs ipc call` per notch cost a whole Qt process (100-250 ms, and uneven), which made the notches arrive in bunches.
//    The IPC calls (`fzoom out|in|reset`) still work.
Singleton {
    id: root
    readonly property real step: 0.45
    readonly property real max: 20
    readonly property real omega: 8           // spring stiffness: settles in about half a second
    property real target: 0
    property real level: 0
    property real vel: 0
    function out() { target = Math.min(max, target + step); }
    function inn() { target = Math.max(0, target - step); }
    function reset() { target = 0; }
    // a new wallpaper starts at home (the preview shows home), at once: no glide, the old picture has faded out by then
    function snap() { target = 0; level = 0; vel = 0; }
    function word(w) { if (w === "out") out(); else if (w === "in") inn(); else if (w === "reset") reset(); }

    FrameAnimation {
        running: Math.abs(root.target - root.level) > 0.0003 || Math.abs(root.vel) > 0.0003
        onTriggered: {
            const dt = Math.min(frameTime, 0.05), w = root.omega, e = Math.exp(-w * dt);
            const x = root.level - root.target, t = root.vel + w * x;
            let nx = (x + t * dt) * e, nv = (root.vel - w * t * dt) * e;
            if (Math.abs(nx) < 0.0003 && Math.abs(nv) < 0.0003) { nx = 0; nv = 0; }
            root.level = Math.max(0, root.target + nx);
            root.vel = nv;
        }
    }

    // the notch channel: the file is emptied when the shell starts, then followed
    Process {
        running: true
        command: ["sh", "-c", "f=\"${XDG_RUNTIME_DIR:-/tmp}/hc-fzoom\"; : > \"$f\"; exec tail -n0 -F \"$f\""]
        stdout: SplitParser { onRead: line => root.word(line.trim()) }
    }
}
