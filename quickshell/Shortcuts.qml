pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Every keyboard shortcut, for the key sheet (Super+/) and Settings > Keybinds.
//   ../hypr/keybinds.json                         the defaults, and every action a shortcut can do
//   ~/.config/hyprland-config/keybinds.json       a person's own changes ($HC_KEYBINDS overrides the file: tests); only this writes it
// ../hypr/keybinds.lua binds both. Changes are made to `user`; commit() writes and binds them, discard() forgets them.
Singleton {
    id: root

    property var base: ({ actions: [], defaults: [], sheet: [] })
    readonly property var nothing: ({ changed: {}, added: [], board: {} })     // board: the keyboard drawn in Settings, { size, form }
    property var saved: nothing         // what the file says
    property var user: nothing          // with the changes that are not saved yet
    property var bound: nothing         // what was saved when Hyprland was last asked for its binds
    readonly property bool dirty: Appearance.canon(user) !== Appearance.canon(saved)
    property bool busy: false           // saving
    property string dir: ""             // the folder of keybinds.json and keybinds.lua
    property string error: ""
    property bool broken: false         // the person's file can't be read: shown, never overwritten
    readonly property bool ready: base.defaults.length > 0

    // ---------------- keys ----------------
    // "SUPER + SHIFT + mouse_up" -> { mods: ["SUPER", "SHIFT"], key: "mouse_up" }
    readonly property var modNames: ["SUPER", "CTRL", "ALT", "SHIFT"]
    function parse(keys) {
        const parts = keys.split("+").map(p => p.trim()).filter(p => p), up = parts.map(p => p.toUpperCase());
        return { mods: modNames.filter(m => up.indexOf(m) >= 0), key: parts.find((p, i) => modNames.indexOf(up[i]) < 0) || "" };
    }
    function join(mods, key) { return modNames.filter(m => mods.indexOf(m) >= 0).concat(key ? [key] : []).join(" + "); }
    function plain(keys) { const p = parse(keys); return join(p.mods, p.key).toLowerCase(); }      // to compare two
    readonly property var pretty: ({ super: "Super", ctrl: "Ctrl", alt: "Alt", shift: "Shift", return: "Enter", period: ".", comma: ",", slash: "/", backslash: "\\", semicolon: ";",
        apostrophe: "'", grave: "`", minus: "-", equal: "=", bracketleft: "[", bracketright: "]", prior: "Page Up", next: "Page Down", page_up: "Page Up", page_down: "Page Down", escape: "Esc",
        caps_lock: "Caps Lock", num_lock: "Num Lock", scroll_lock: "Scroll Lock", "mouse:272": "Left button", "mouse:273": "Right button", "mouse:274": "Middle button", "mouse:275": "Back button", "mouse:276": "Forward button",
        mouse_up: "Scroll up", mouse_down: "Scroll down", mouse_left: "Scroll left", mouse_right: "Scroll right", xf86audioraisevolume: "Volume up", xf86audiolowervolume: "Volume down",
        xf86audiomute: "Mute", xf86audiomicmute: "Mic mute", xf86monbrightnessup: "Brightness up", xf86monbrightnessdown: "Brightness down", xf86audionext: "Next track",
        xf86audioprev: "Previous track", xf86audioplay: "Play", xf86audiopause: "Pause",
        "code:79": "Num 7", "code:80": "Num 8", "code:81": "Num 9", "code:82": "Num -", "code:83": "Num 4", "code:84": "Num 5", "code:85": "Num 6", "code:86": "Num +", "code:87": "Num 1",
        "code:88": "Num 2", "code:89": "Num 3", "code:90": "Num 0", "code:91": "Num .", "code:63": "Num *", "code:104": "Num Enter", "code:106": "Num /" })
    function caps(keys) {
        const p = parse(keys);
        return p.mods.concat(p.key ? [p.key] : []).map(k => {
            const l = k.toLowerCase();
            return pretty[l] || (k.length === 1 ? k.toUpperCase() : (l.charAt(0).toUpperCase() + l.slice(1)).replace(/_/g, " "));
        });
    }

    // ---------------- actions ----------------
    function action(kind) { return base.actions.find(a => a.kind === kind) || null; }
    function nameOf(what) {
        if (!what) return "";
        if (what[0] === "app") { const a = DesktopEntries.applications.values.find(x => x.id === what[1]); return a ? a.name : what[1]; }
        if (what[0] === "command") return what[1];
        const a = action(what[0]), o = a && a.options ? a.options[what[1]] : null;
        return o ? o.name : what.join(" ");
    }

    // ---------------- the list ----------------
    // { id, keys, do, name, group, on, own (made by the person), changed (a default that was changed), outside (from local.lua: shown only) }
    readonly property var entries: listOf(user)
    function listOf(user) {
        const out = [];
        const put = (id, keys, what, more) => { const a = root.action(what[0]); out.push(Object.assign({ id: id, keys: keys, do: what, name: root.nameOf(what), group: a ? a.group : "Other",
            kind: a ? a.name : "", on: true, own: false, changed: false, outside: false }, more)); };
        for (const d of base.defaults) {
            const id = d.id || d.do.join("."), c = user.changed[id];
            put(id, c && c.keys || d.keys, c && c.do || d.do, { on: !(c && c.off), changed: !!c });
        }
        for (const a of user.added) put(a.id, a.keys, a.do, { on: !a.off, own: true });
        const taken = {};
        for (const e of out) if (e.on) taken[root.plain(e.keys)] = true;
        for (const d of base.defaults) { const c = bound.changed[d.id || d.do.join(".")]; if (!(c && c.off)) taken[root.plain(c && c.keys || d.keys)] = true; }
        for (const a of bound.added) if (!a.off) taken[root.plain(a.keys)] = true;
        for (const o of outside) if (!taken[root.plain(o.keys)]) out.push({ id: "outside:" + o.keys, keys: o.keys, do: null, name: o.name || "Custom shortcut", group: "Other", kind: "local.lua",
            on: true, own: false, changed: false, outside: true });
        return out;
    }
    function holder(keys, exceptId) { const k = plain(keys); return entries.find(e => e.on && e.id !== exceptId && plain(e.keys) === k) || null; }

    // what is bound by local.lua, seen by asking Hyprland (Settings asks when it opens; the sheet doesn't need it)
    property var outside: []
    function look() { live.running = true; }
    Process {
        id: live
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const found = {};
                    for (const b of JSON.parse(text)) {
                        if (b.submap) continue;
                        const mods = [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]].filter(m => b.modmask & m[0]).map(m => m[1]);
                        const keys = root.join(mods, b.key || (b.keycode ? "code:" + b.keycode : ""));
                        if (keys) found[keys] = { keys: keys, name: b.description };
                    }
                    root.bound = root.saved;
                    root.outside = Object.values(found);
                } catch (e) { console.warn("binds:", e); }
            }
        }
    }

    // ---------------- changes ----------------
    function edit(change) {
        if (broken || !ready) return;
        const u = JSON.parse(JSON.stringify(user));
        change(u);
        for (const id in u.changed) {           // the same as the default again: nothing to remember
            const d = base.defaults.find(x => (x.id || x.do.join(".")) === id), c = u.changed[id];
            if (!d) continue;
            if (c.keys && plain(c.keys) === plain(d.keys)) delete c.keys;
            if (c.do && c.do.join("\n") === d.do.join("\n")) delete c.do;
            if (!c.off) delete c.off;
            if (!Object.keys(c).length) delete u.changed[id];
        }
        user = u;
    }
    property var before: nothing
    function commit() { if (broken || !dirty) return; busy = true; before = saved; saved = user; file.setText(JSON.stringify(user, null, 2) + "\n"); }
    function discard() { user = saved; }
    function put(u, id, values) {
        const a = u.added.find(x => x.id === id);
        if (a) Object.assign(a, values); else u.changed[id] = Object.assign(u.changed[id] || {}, values);
    }
    // a new shortcut (id "") or a changed one; whatever had these keys is switched off
    function save(id, keys, what) {
        const other = holder(keys, id);
        edit(u => {
            if (other && !other.outside) put(u, other.id, { off: true });
            if (id) put(u, id, { keys: keys, do: what, off: false });
            else u.added.push({ id: "own-" + Date.now().toString(36), keys: keys, do: what });
        });
    }
    function setOn(id, on) {
        const me = entries.find(e => e.id === id), other = on && me ? holder(me.keys, id) : null;
        edit(u => { if (other && !other.outside) put(u, other.id, { off: true }); put(u, id, { off: !on }); });
    }
    function setDefault(what, action) { edit(u => put(u, "default." + what, { do: action })); }      // Settings > Applications
    function reset(id) {
        const d = base.defaults.find(x => (x.id || x.do.join(".")) === id), other = d ? holder(d.keys, id) : null;
        edit(u => { if (other && !other.outside) put(u, other.id, { off: true }); delete u.changed[id]; });
    }
    function remove(id) { edit(u => { u.added = u.added.filter(a => a.id !== id); }); }
    function resetAll() { edit(u => { u.changed = {}; u.added = []; }); }

    function setBoard(values) { edit(u => { u.board = Object.assign(u.board || {}, values); }); }

    FileView {
        id: file
        path: Quickshell.env("HC_KEYBINDS") || (Quickshell.env("HOME") + "/.config/hyprland-config/keybinds.json")
        printErrors: false              // no file = only the defaults
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { const o = JSON.parse(text()), keep = root.dirty; root.saved = { changed: o.changed || {}, added: o.added || [], board: o.board || {} }; if (!keep) root.user = root.saved; root.broken = false; root.error = ""; }
            catch (e) { root.broken = true; root.error = "keybinds.json could not be read: " + e.message; }
        }
        onSaved: { apply.running = false; apply.running = true; }
        onSaveFailed: { root.saved = root.before; root.busy = false; root.error = "The shortcuts could not be saved"; }
    }
    Process {
        id: apply
        command: ["hyprctl", "eval", "dofile(\"" + root.dir + "/keybinds.lua\").user()"]
        stdout: StdioCollector { id: said }
        onExited: { const t = said.text.trim(); root.error = t === "ok" || t === "" ? "" : t; root.busy = false; root.look(); }
    }

    // the folder: next to this shell, or (a shell copied elsewhere) the installed one
    Process {
        running: true
        command: ["sh", "-c", "for d in \"$1/../hypr\" \"${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hc\"; do [ -f \"$d/keybinds.json\" ] && cd \"$d\" && pwd -P && break; done", "sh", Quickshell.shellDir]
        stdout: StdioCollector { onStreamFinished: root.dir = text.trim() }
    }
    FileView {
        path: root.dir ? root.dir + "/keybinds.json" : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.base = JSON.parse(text()); } catch (e) { console.warn("keybinds.json:", e); } }
    }

    // ---------------- the key sheet ----------------
    // [group, [[keycaps, what it does], ...]]; a family of shortcuts (Super + Arrows) is one line until one of them is changed
    readonly property var groups: {
        const by = {}, out = [];
        const now = listOf(saved);
        for (const e of now) by[e.id] = e;
        for (const g of base.sheet) {
            const rows = [];
            for (const r of g[1]) {
                const ids = [].concat(r[0]), all = ids.map(i => by[i]).filter(e => e);
                if (r[2] && all.every(e => !e.changed)) { rows.push([r[2], r[1]]); continue; }
                for (const e of all) if (e.on) rows.push([root.caps(e.keys), ids.length > 1 || e.do.join(".") !== ids[0] ? e.name : r[1]]);
            }
            out.push([g[0], rows]);
        }
        const own = now.filter(e => e.own && e.on).map(e => [root.caps(e.keys), e.name]);
        return own.length ? out.concat([["Custom", own]]) : out;
    }
}
