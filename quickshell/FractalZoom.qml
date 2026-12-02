pragma Singleton
import QtQuick
import Quickshell

// How far the live fractal wallpaper is zoomed out (Super+Shift+scroll). `level` is the natural log of the view's span: 0 = as made,
// each notch adds `step`; the renderer blends octaves of the world, so there is no limit where it turns to static (the cap is 20: about 5 hundred million times). It glides, and stays until you zoom back
// in (scroll the other way) or reset (Super+Shift+0). Baked packs ignore it.
Singleton {
    id: root
    readonly property real step: 0.9
    readonly property real max: 20
    property real target: 0
    property real level: target
    Behavior on level { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
    function out() { target = Math.min(max, target + step); }
    function inn() { target = Math.max(0, target - step); }
    function reset() { target = 0; }
}
