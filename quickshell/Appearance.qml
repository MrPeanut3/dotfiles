pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What Settings > Appearance changes, kept in ~/.config/hyprland-config/appearance.json ($HC_APPEARANCE overrides the file: tests).
// The file holds only what was touched. A change shows here at once, is saved a moment later and then applied:
//   colours            bin/hc-wallpaper --recolour (bin/palette.py): shell, window borders, terminal, apps
//   windows, motion    ../hypr/appearance.lua; the shell's own animations follow `motion` through Theme
Singleton {
    id: root

    // windows and motion: the same as in ../hypr/appearance.lua
    readonly property var defaults: ({
        colours: { source: "wallpaper", mode: "auto", accent: "", base: "dark" },      // base: dark, light or a colour
        windows: { inactive: 0.16, blur: true, shadow: true, round: 0 },
        motion: { on: true, speed: 1 }
    })
    property var user: ({})
    property string error: ""
    property bool broken: false                 // the file can't be read: shown, never overwritten
    readonly property bool changed: Object.keys(user).length > 0

    readonly property var colours: group("colours")
    readonly property var windows: group("windows")
    readonly property var motion: group("motion")
    readonly property bool custom: colours.source === "custom" && colours.accent !== ""
    readonly property real pace: motion.on ? 1 / Math.max(0.25, Math.min(4, motion.speed)) : 0      // how long an animation takes, times
    property bool seen: false                   // the file has been read once
    signal applied()                            // new colours are in place

    function group(name) { return Object.assign({}, defaults[name], user[name] || {}); }
    function set(name, values) {
        if (broken) return;
        const u = Object.assign({}, user);
        u[name] = Object.assign({}, u[name] || {}, values);
        user = u;
        later(name === "colours");
    }
    function reset() { if (broken) return; user = {}; later(true); later(false); }

    // a dragged slider: windows follow while it moves, colours (every app repaints) when it rests
    property bool newColours: false
    property bool newWindows: false
    function later(colour) { if (colour) { newColours = true; rest.restart(); } else { newWindows = true; if (!beat.running) beat.start(); } }
    Timer { id: rest; interval: 220; onTriggered: root.save() }
    Timer { id: beat; interval: 120; onTriggered: root.save() }
    function save() { file.setText(JSON.stringify(user, null, 2) + "\n"); }

    FileView {
        id: file
        path: Quickshell.env("HC_APPEARANCE") || (Quickshell.env("HOME") + "/.config/hyprland-config/appearance.json")
        printErrors: false                      // no file = the defaults above
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            if (rest.running || beat.running) return;       // what is being changed here is newer
            try {
                const now = JSON.parse(text()) || {}, edited = root.seen && JSON.stringify(now) !== JSON.stringify(root.user);
                root.user = now; root.seen = true;
                if (edited) { root.newColours = true; root.newWindows = true; root.apply(); }       // changed by hand
                if (root.broken) root.error = "";
                root.broken = false;
            } catch (e) { root.broken = true; root.error = "appearance.json could not be read: " + e.message; }
        }
        onSaved: root.apply()
        onSaveFailed: root.error = "The settings could not be saved"
    }
    function apply() {
        if (newWindows && !wins.running) { newWindows = false; wins.running = true; }
        if (newColours && !rest.running && !paint.running) { newColours = false; paint.running = true; }
    }
    Process {
        id: wins
        command: ["sh", "-c", "cd \"$1\" && hyprctl eval \"dofile(\\\"$(pwd -P)/appearance.lua\\\").apply(true)\"", "sh", Quickshell.shellDir + "/../hypr"]
        stdout: StdioCollector { id: said }
        onExited: { const t = said.text.trim(); root.error = t === "ok" || t === "" ? "" : t; root.apply(); }
    }
    Process {
        id: paint
        command: [Quickshell.shellDir + "/../bin/hc-wallpaper", "--recolour"]
        stderr: StdioCollector { id: cried }
        onExited: code => { root.error = code === 0 ? "" : "The colours could not be applied: " + cried.text.trim().split("\n").pop(); root.applied(); root.apply(); }
    }
}
