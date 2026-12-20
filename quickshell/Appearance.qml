pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What Settings > Appearance changes, kept in ~/.config/hyprland-config/appearance.json ($HC_APPEARANCE overrides the file: tests).
// The file holds only what was touched. Changes are made to `user` (and `walls`) and show only in Settings; commit() writes and applies
// them, discard() forgets them. What applies them:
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
    property var saved: ({})                    // what the file says
    property var user: ({})                     // with the changes that are not saved yet
    property var walls: ({})                    // wallpapers picked but not saved yet: { "<monitor>": path }
    property string error: ""
    property bool broken: false                 // the file can't be read: shown, never overwritten
    property bool seen: false                   // the file has been read once

    // in use
    readonly property var windows: group(saved, "windows")
    readonly property var motion: group(saved, "motion")
    readonly property real pace: motion.on ? 1 / Math.max(0.25, Math.min(4, motion.speed)) : 0      // how long an animation takes, times
    // being changed (Settings)
    readonly property var next: ({ colours: group(user, "colours"), windows: group(user, "windows"), motion: group(user, "motion") })
    readonly property bool custom: next.colours.source === "custom" && next.colours.accent !== ""
    readonly property bool dirtyColours: canon(paint(user)) !== canon(paint(saved))
    readonly property bool dirtyWindows: ["windows", "motion"].some(g => canon(group(user, g)) !== canon(group(saved, g)))
    readonly property bool dirty: dirtyColours || dirtyWindows || Object.keys(walls).length > 0
    property bool writing: false
    readonly property bool busy: writing || newColours || newWindows || wins.running || painter.running

    function group(from, name) { return Object.assign({}, defaults[name], from[name] || {}); }
    // the part of the colours that counts: an accent means nothing while they come from the wallpaper
    function paint(from) { const c = group(from, "colours"); return c.source === "custom" && c.accent ? { accent: c.accent, base: c.base } : { mode: c.mode }; }
    // the same text for the same content, whatever the order
    function canon(o) { return JSON.stringify(o, (k, v) => v && typeof v === "object" && !Array.isArray(v) ? Object.keys(v).sort().reduce((r, n) => { r[n] = v[n]; return r; }, {}) : v); }

    function set(name, values) {
        if (broken) return;
        const u = Object.assign({}, user);
        u[name] = Object.assign({}, u[name] || {}, values);
        user = u;
    }
    function wallOf(screen) { return walls[screen] || Wallpapers.of(screen); }
    function setWall(screen, path) { const w = Object.assign({}, walls); if (path === Wallpapers.of(screen)) delete w[screen]; else w[screen] = path; walls = w; }
    function reset() { if (!broken) user = {}; }
    function discard() { user = saved; walls = {}; }

    property bool newColours: false
    property bool newWindows: false
    property var newWalls: []                   // monitor, path, monitor, path, ...
    property var before: ({})
    function commit() {
        if (broken || !dirty) return;
        newColours = dirtyColours || Object.keys(walls).length > 0;
        newWindows = dirtyWindows;
        newWalls = Object.keys(walls).reduce((l, m) => l.concat([m, walls[m]]), []);
        const same = canon(user) === canon(saved);
        before = saved; saved = user; walls = {};
        if (same) apply(); else { writing = true; file.setText(JSON.stringify(user, null, 2) + "\n"); }
    }

    FileView {
        id: file
        path: Quickshell.env("HC_APPEARANCE") || (Quickshell.env("HOME") + "/.config/hyprland-config/appearance.json")
        printErrors: false                      // no file = the defaults above
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            if (root.writing) return;
            try {
                const now = JSON.parse(text()) || {}, edited = root.seen && root.canon(now) !== root.canon(root.saved), keep = root.dirty;
                root.saved = now; root.seen = true;
                if (!keep) root.user = now;
                if (edited) { root.newColours = true; root.newWindows = true; root.apply(); }       // changed by hand
                if (root.broken) root.error = "";
                root.broken = false;
            } catch (e) { root.broken = true; root.error = "appearance.json could not be read: " + e.message; }
        }
        onSaved: { root.writing = false; root.apply(); }
        onSaveFailed: { root.saved = root.before; root.writing = root.newColours = root.newWindows = false; root.error = "The settings could not be saved"; }
    }
    function apply() {
        if (newWindows && !wins.running) { wins.running = true; newWindows = false; }
        if (newColours && !painter.running) {
            painter.command = ["sh", "-c", "s=$1; shift; while [ $# -gt 1 ]; do \"$s\" \"$1\" \"$2\" || exit 1; shift 2; done; \"$s\" --recolour", "sh", Wallpapers.script].concat(newWalls);
            newWalls = []; painter.running = true; newColours = false;
        }
    }
    Process {
        id: wins
        command: ["sh", "-c", "cd \"$1\" && hyprctl eval \"dofile(\\\"$(pwd -P)/appearance.lua\\\").apply(true)\"", "sh", Quickshell.shellDir + "/../hypr"]
        stdout: StdioCollector { id: said }
        onExited: { const t = said.text.trim(); root.error = t === "ok" || t === "" ? "" : t; root.apply(); }
    }
    Process {
        id: painter
        stderr: StdioCollector { id: cried }
        onExited: code => { root.error = code === 0 ? "" : "The colours could not be applied: " + cried.text.trim().split("\n").pop(); root.apply(); }
    }
}
