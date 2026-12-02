pragma Singleton
import QtQuick
import Quickshell

// How far the live fractal wallpaper is zoomed out (Super+Shift+scroll). `level` is the natural log of the view's span: 0 = as made,
// each notch adds `step`; the renderer blends octaves of the world, so there is no limit where it turns to static (cap 20: about 5*10^8).
// It stays until you zoom back in (scroll the other way) or reset (Super+Shift+0).
//
// Smooth: `level` chases `target` every frame by a share of the remaining distance (an exponential glide that never restarts, however fast
// the notches come; a Behavior/NumberAnimation restarted with every notch and stuttered, like the pan once did). Wheel notches are small
// and add up, so a fast scroll zooms fast and a single notch is a gentle step.
Singleton {
    id: root
    readonly property real step: 0.45
    readonly property real max: 20
    readonly property real tau: 0.16        // seconds: the glide's time constant
    property real target: 0
    property real level: 0
    function out() { target = Math.min(max, target + step); }
    function inn() { target = Math.max(0, target - step); }
    function reset() { target = 0; }

    FrameAnimation {
        running: Math.abs(root.target - root.level) > 0.0005
        onTriggered: {
            const k = 1 - Math.exp(-Math.min(frameTime, 0.05) / root.tau);
            const d = root.target - root.level;
            root.level = Math.abs(d) < 0.001 ? root.target : root.level + d * k;
        }
    }
}
