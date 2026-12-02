pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The ASCII wallpapers' effects and the screen saver, set in the wallpaper picker (Super+W, Effects) and kept in
// ~/.config/hyprland-config/effects.json ($HC_EFFECTS overrides the file: tests).
Singleton {
    id: root

    // what "Reset to defaults" goes back to
    readonly property var defaults: ({ motionOn: true, motionSpeed: 1, mouseOn: true, mouseReach: 36, bendOn: true, bend: 0.12, vignetteOn: false, vignette: 1,
                                       saverOn: true, saverMins: 5, saverSpeed: 1 })

    property bool motionOn: defaults.motionOn         // live fractals move on their own
    property real motionSpeed: defaults.motionSpeed   // times
    property bool mouseOn: defaults.mouseOn           // the wallpaper follows the mouse
    property real mouseReach: defaults.mouseReach     // screen pixels with the pointer at the edge
    property bool bendOn: defaults.bendOn             // pincushion
    property real bend: defaults.bend                 // share a corner's source is pulled in
    property bool vignetteOn: defaults.vignetteOn     // dark corners
    property real vignette: defaults.vignette         // how dark, 1 = full
    property bool saverOn: defaults.saverOn           // screen saver after saverMins without input
    property real saverMins: defaults.saverMins
    property real saverSpeed: defaults.saverSpeed     // how fast it zooms in, times

    // what may be stored: key -> [lowest, highest] for numbers, null for switches
    readonly property var keys: ({ motionOn: null, motionSpeed: [0.25, 3], mouseOn: null, mouseReach: [4, 100], bendOn: null, bend: [0.02, 0.3], vignetteOn: null, vignette: [0.2, 1],
                                   saverOn: null, saverMins: [0.05, 60], saverSpeed: [0.25, 3] })

    function put(key, value) {
        const r = keys[key];
        if (r === undefined) return;
        if (r === null) root[key] = !!value;
        else if (isFinite(value)) root[key] = Math.max(r[0], Math.min(r[1], Number(value)));
    }
    function set(key, value) { put(key, value); save.restart(); }
    function reset() { for (const k in defaults) put(k, defaults[k]); save.restart(); }

    // qs -c hyprland-config ipc call shell fmotion <toggle | off | on | speed>
    function motion(what) {
        const w = String(what).trim(), n = Number(w);
        if (w === "toggle") set("motionOn", !motionOn);
        else if (w === "off" || w === "0") set("motionOn", false);
        else if (w === "on") set("motionOn", true);
        else if (w !== "" && isFinite(n) && n > 0) { put("motionSpeed", n); set("motionOn", true); }
        else return "use toggle, off, on or a speed";
        return motionOn ? "motion " + motionSpeed : "motion off";
    }

    Timer {
        id: save
        interval: 300            // a dragged slider writes once, when it rests
        onTriggered: { const o = {}; for (const k in root.keys) o[k] = root[k]; file.setText(JSON.stringify(o, null, 2) + "\n"); }
    }
    FileView {
        id: file
        path: Quickshell.env("HC_EFFECTS") || (Quickshell.env("HOME") + "/.config/hyprland-config/effects.json")
        printErrors: false       // no file = the defaults above
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            if (save.running) return;       // what is being changed here is newer
            try { const o = JSON.parse(text()); for (const k in o) root.put(k, o[k]); } catch (e) {}
        }
    }
}
