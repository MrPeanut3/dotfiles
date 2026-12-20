import QtQuick
import qs

// Keyboard layout, typing, mouse and touchpad. Where nothing was changed here, Hyprland's own values show.
Page {
    id: page
    title: "Mouse & keyboard"
    hint: "Keyboard layout, pointer speed and scrolling"
    error: Config.error
    readonly property var names: ["input:kb_layout", "input:numlock_by_default", "input:repeat_rate", "input:repeat_delay", "input:sensitivity", "input:accel_profile", "input:natural_scroll", "input:touchpad:natural_scroll"]
    readonly property var now: {
        const o = {};
        for (const line of opts.out.split("\n")) { try { const v = JSON.parse(line); o[v.option] = v.str ?? v.bool ?? v.int ?? v.float; } catch (e) {} }
        return o;
    }
    function of(name, start) { const v = now["input:" + name]; return v === undefined ? start : v; }
    Read { id: opts; command: ["sh", "-c", "for o in \"$@\"; do hyprctl getoption \"$o\" -j | tr -d '\\n'; echo; done", "sh"].concat(page.names) }
    readonly property var mine: Config.next("input")
    function val(key, name, start) { return mine[key] === undefined ? of(name, start) : mine[key]; }
    // a change; back at what is in use and not saved before = no change
    function put(key, value, current) {
        const old = (Config.saved.input || {})[key], n = Object.assign({}, Config.user.input || {});
        if (old === undefined && value === current) delete n[key]; else n[key] = value;
        Config.replace("input", Object.keys(n).length ? n : undefined);
    }
    // every layout there is, the one in use first if it isn't among them
    Read { id: xkb; command: ["sed", "-n", "/^! layout/,/^! variant/{/^!/d;/^ *$/d;p}", "/usr/share/X11/xkb/rules/evdev.lst"] }
    readonly property var layouts: {
        const l = xkb.out.split("\n").map(x => x.match(/^\s*(\S+)\s+(.+)$/)).filter(m => m && m[1] !== "custom").map(m => [m[1], m[2]]).sort((a, b) => a[1].localeCompare(b[1]));
        const now = String(of("kb_layout", "us"));
        return l.some(x => x[0] === now) ? l : [[now, now + " (custom)"]].concat(l);
    }

    Group {
        title: "Keyboard"
        Line { title: "Keyboard layout"; Choice { search: true; start: page.val("layout", "kb_layout", "us"); options: page.layouts; onPicked: v => page.put("layout", v, page.of("kb_layout", "us")) } }
        Line { title: "Enable Num Lock at startup"; Toggle { on: !!page.val("numlock", "numlock_by_default", false); onToggled: page.put("numlock", !on, !!page.of("numlock_by_default", false)) } }
        Line { title: "Repeat rate"; Amount { value: page.val("rate", "repeat_rate", 25); from: 5; to: 80; step: 1; say: v => v + " / s"; onMoved: v => page.put("rate", v, page.of("repeat_rate", 25)) } }
        Line { title: "Repeat delay"; Amount { value: page.val("delay", "repeat_delay", 600); from: 150; to: 1000; step: 10; say: v => v + " ms"; onMoved: v => page.put("delay", v, page.of("repeat_delay", 600)) } }
    }
    Group {
        title: "Mouse"
        Line { title: "Pointer speed"; Amount { value: page.val("speed", "sensitivity", 0); from: -1; to: 1; step: 0.05; say: v => (v > 0 ? "+" : "") + v.toFixed(2); onMoved: v => page.put("speed", Math.round(v * 100) / 100, page.of("sensitivity", 0)) } }
        Line { title: "Pointer acceleration"; Toggle { on: page.mine.accel === undefined ? page.of("accel_profile", "") !== "flat" : page.mine.accel; onToggled: page.put("accel", !on, page.of("accel_profile", "") !== "flat") } }
        Line { title: "Natural scrolling"; Toggle { on: !!page.val("natural", "natural_scroll", false); onToggled: page.put("natural", !on, !!page.of("natural_scroll", false)) } }
    }
    Group {
        title: "Touchpad"
        visible: pads.out.trim() === "yes" || !pads.done
        Line { title: "Natural scrolling"; Toggle { on: !!page.val("padNatural", "touchpad:natural_scroll", false); onToggled: page.put("padNatural", !on, !!page.of("touchpad:natural_scroll", false)) } }
    }
    Read { id: pads; command: ["sh", "-c", "grep -qi touchpad /proc/bus/input/devices && echo yes || echo no"] }
    Connections { target: Config; function onDone() { opts.running = true; } }
}
