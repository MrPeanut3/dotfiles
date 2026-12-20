pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The settings that have no file of their own (Appearance and Shortcuts have), in ~/.config/hyprland-config/settings.json ($HC_SETTINGS
// overrides it: tests). The file holds only what was touched. Like there, Settings changes `user`, and commit() writes and applies it.
//   input, displays, startup     ../hypr/settings.lua
//   night, notify, idle, stealth the shell itself: NightLight, Notifs, Popups, LockScreen, Idle, Stealth
// Things that are kept elsewhere (Wi-Fi on or off, the primary display, ...) wait in `wants` until then: `actions` says how each is done.
Singleton {
    id: root

    readonly property var defaults: ({
        input: {}, displays: {},                                                    // nothing = as Hyprland's config has it
        night: { on: false, kelvin: 4000, when: "always" },                         // when: always or sunset
        notify: { dnd: false, secs: 6, where: "right", locked: false },             // where: left, middle or right; locked: also on the lock screen
        idle: { lock: 0, dark: 0, sleep: 0, lockSleep: true },                      // minutes, 0 = never
        startup: { apps: [] },                                                      // desktop entries
        stealth: { on: false, dark: true, lights: true, mute: true, lock: false }
    })
    readonly property var pageOf: ({ input: "input", displays: "display", night: "display", notify: "notifications", idle: "power", startup: "apps", stealth: "extras" })
    property var saved: ({})
    property var user: ({})
    property var wants: ({})            // { "<what>": { page, value } }
    property string error: ""
    property bool broken: false         // the file can't be read: shown, never overwritten

    function merged(from, group) { return Object.assign({}, defaults[group], from[group] || {}); }
    function now(group) { return merged(saved, group); }
    function next(group) { return merged(user, group); }
    readonly property var changed: Object.keys(defaults).filter(g => Appearance.canon(merged(user, g)) !== Appearance.canon(merged(saved, g)))
    readonly property var dirty: changed.map(g => pageOf[g]).concat(Object.values(wants).map(w => w.page)).filter((p, i, all) => all.indexOf(p) === i)

    function set(group, values) { if (broken) return; const u = Object.assign({}, user); u[group] = Object.assign({}, u[group] || {}, values); user = u; }
    function replace(group, values) { if (broken) return; const u = Object.assign({}, user); if (values) u[group] = values; else delete u[group]; user = u; }
    // at once, for a tile in a menu or a shortcut
    function put(group, values) {
        if (broken) return;
        const s = Object.assign({}, saved); s[group] = Object.assign({}, s[group] || {}, values);
        set(group, values); saved = s; write();
    }
    function want(page, what, value, current) { const w = Object.assign({}, wants); if (value === current) delete w[what]; else w[what] = { page: page, value: value }; wants = w; }
    function wanted(what, current) { return wants[what] ? wants[what].value : current; }
    function discard() { user = saved; wants = {}; }

    // ---------------- saving ----------------
    property bool writing: false
    property var before: ({})
    property var toApply: []            // the groups Hyprland has to hear about
    property var queue: []              // commands of `wants`
    readonly property bool busy: writing || toApply.length > 0 || queue.length > 0 || hypr.running || doer.running || Displays.trying
    function write() { writing = true; file.setText(JSON.stringify(saved, null, 2) + "\n"); }
    function commit() {
        const groups = changed, w = wants;
        if (!dirty.length) return;
        error = ""; wants = {};
        for (const k in w) {
            if (k === "saver") Effects.set("saverOn", w[k].value);
            else if (k === "saverMins") Effects.set("saverMins", w[k].value);
            else queue = queue.concat([actions(k, w[k].value)]);
        }
        if (groups.length) {
            before = saved; saved = user;
            if (groups.indexOf("displays") >= 0) Displays.remember(before.displays);
            toApply = groups.filter(g => g === "input" || g === "displays");
            write();
        }
        nextAction();
    }

    readonly property string bin: Quickshell.shellDir + "/../bin/"
    function actions(what, v) {
        const sh = (script, ...args) => ["sh", "-c", script, "sh"].concat(args);
        if (what === "wifi") return ["nmcli", "radio", "wifi", v ? "on" : "off"];
        if (what === "bluetooth") return v ? sh("rfkill unblock bluetooth; for i in 1 2 3 4 5 6; do bluetoothctl power on >/dev/null && exit 0; sleep 0.5; done; echo 'Bluetooth could not be turned on' >&2; exit 1")
            : ["bluetoothctl", "power", "off"];
        if (what === "primary") return sh("f=\"$HOME/.config/hyprland-config/primary\"; mkdir -p \"${f%/*}\" && printf '%s\\n' \"$1\" > \"$f\" && hyprctl eval \"hl.config({ cursor = { default_monitor = '$1' } })\" >/dev/null; \"$2\" --recolour", v, Wallpapers.script);
        if (what === "browser") return ["xdg-settings", "set", "default-web-browser", v + ".desktop"];
        if (what === "files") return ["xdg-mime", "default", v + ".desktop", "inode/directory"];
        if (what === "terminal") return sh("f=\"${XDG_CONFIG_HOME:-$HOME/.config}/xdg-terminals.list\"; { echo \"$1.desktop\"; grep -vxF \"$1.desktop\" \"$f\" 2>/dev/null; } > \"$f.new\"; mv \"$f.new\" \"$f\"", v);
        if (what === "autoUpdate") return [bin + "hc-update", "auto", v ? "on" : "off"];
        if (what === "loginpad") return [bin + "hc-loginpad", v ? "on" : "off"];
        return ["true"];
    }
    function nextAction() { if (doer.running || !queue.length) return; doer.command = queue[0]; doer.running = true; queue = queue.slice(1); }
    Process {
        id: doer
        stderr: StdioCollector { id: cried }
        onExited: code => { if (code !== 0) root.error = cried.text.trim().split("\n").pop() || "A setting could not be applied"; Qt.callLater(root.nextAction); root.done(); }
    }
    signal done()                       // something was applied: whoever shows the current state looks again

    function nextApply() {
        if (hypr.running || !toApply.length) return;
        hypr.group = toApply[0]; hypr.running = true; toApply = toApply.slice(1);
    }
    Process {
        id: hypr
        property string group
        command: ["sh", "-c", "cd \"$1\" && hyprctl eval \"dofile(\\\"$(pwd -P)/settings.lua\\\").apply(\\\"$2\\\")\"", "sh", Quickshell.shellDir + "/../hypr", group]
        stdout: StdioCollector { id: said }
        onExited: {
            const t = said.text.trim();
            if (t !== "ok" && t !== "") root.error = t;
            if (group === "displays") Displays.ask();
            Qt.callLater(root.nextApply); root.done();
        }
    }

    property bool seen: false
    FileView {
        id: file
        path: Quickshell.env("HC_SETTINGS") || (Quickshell.env("HOME") + "/.config/hyprland-config/settings.json")
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            if (root.writing) return;
            try {
                const o = JSON.parse(text()) || {}, keep = root.changed.length > 0;
                root.saved = o;
                if (!keep) root.user = o;
                if (root.broken) root.error = "";
                root.broken = false;
            } catch (e) { root.broken = true; root.error = "settings.json could not be read: " + e.message; }
        }
        onSaved: { root.writing = false; root.nextApply(); }
        onSaveFailed: { root.saved = root.before; root.writing = false; root.toApply = []; root.error = "The settings could not be saved"; }
    }
}
