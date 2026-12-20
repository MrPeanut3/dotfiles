pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The monitors for Settings > Display: how they are now (`live`) and how they would be after saving (`next`).
// Saving asks to keep the new settings and goes back by itself after a while, so a mode the monitor can't show never leaves it black.
// A monitor: { name, label, x, y, scale, turn (0-3), size "2560x1440", hz "143.97", modes: [{ size, hz }] }
Singleton {
    id: root
    property var live: []
    readonly property var next: { const n = Config.next("displays"); return live.map(m => Object.assign({}, m, n[m.name] || {})); }
    function of(name) { return next.find(m => m.name === name) || null; }
    function look() { if (!ask_.running) ask_.running = true; }
    Component.onCompleted: look()
    Connections { target: Hyprland; function onRawEvent(e) { if (/^monitor(added|removed)(v2)?$/.test(e.name)) root.look(); } }
    Process {
        id: ask_
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.live = JSON.parse(text).map(m => {
                        const size = m.width + "x" + m.height;
                        const modes = m.availableModes.map(s => s.match(/^(\d+x\d+)@([\d.]+)/)).filter(s => s).map(s => ({ size: s[1], hz: s[2] }));
                        let best = modes.filter(o => o.size === size).sort((a, b) => Math.abs(a.hz - m.refreshRate) - Math.abs(b.hz - m.refreshRate))[0];
                        if (!best || Math.abs(best.hz - m.refreshRate) > 0.6) { best = { size: size, hz: m.refreshRate.toFixed(2) }; modes.unshift(best); }
                        return { name: m.name, label: [m.make, m.model].filter(s => s).join(" ") || m.name, x: m.x, y: m.y, scale: Number(m.scale.toFixed(4)), turn: m.transform, size: size, hz: best.hz, modes: modes };
                    });
                } catch (e) { console.warn("monitors:", e); }
            }
        }
    }

    // ---------------- changing ----------------
    readonly property var keys: ["size", "hz", "x", "y", "scale", "turn"]
    function plain(m) { const o = {}; for (const k of keys) o[k] = m[k]; return o; }
    function spot(m) {                  // its size on the desktop
        const s = m.size.split("x").map(Number), turned = m.turn % 2 === 1;
        return { w: Math.round((turned ? s[1] : s[0]) / m.scale), h: Math.round((turned ? s[0] : s[1]) / m.scale) };
    }
    // every monitor is written, so none is left to find its own place
    function store(list) {
        const left = Math.min(...list.map(m => m.x)), top = Math.min(...list.map(m => m.y)), saved = Config.saved.displays;
        const all = list.map(m => Object.assign({}, m, { x: m.x - left, y: m.y - top }));
        const l0 = Math.min(...live.map(m => m.x)), t0 = Math.min(...live.map(m => m.y));
        const same = all.every(m => { const l = live.find(x => x.name === m.name); return Appearance.canon(plain(m)) === Appearance.canon(plain(Object.assign({}, l, { x: l.x - l0, y: l.y - t0 }))); });
        const o = Object.assign({}, saved || {});
        for (const m of all) o[m.name] = plain(m);
        Config.replace("displays", same ? saved : o);
    }
    // a new size pushes or pulls whatever stands to the right of it or below
    function change(name, values) {
        const old = of(name), m = Object.assign({}, old, values), a = spot(old), b = spot(m);
        store(next.map(o => o.name === name ? m : Object.assign({}, o, { x: o.x >= old.x + a.w ? o.x + b.w - a.w : o.x, y: o.y >= old.y + a.h ? o.y + b.h - a.h : o.y })));
    }
    // let go of a dragged monitor: to where it touches another and covers none, on the side it was dropped
    function move(name, x, y) {
        const me = spot(of(name)), others = next.filter(m => m.name !== name).map(m => Object.assign({ x: m.x, y: m.y }, spot(m)));
        if (!others.length) return;
        const near = (v, at) => { for (const a of at) if (Math.abs(a - v) < 140) return a; return v; };
        const within = (v, low, high) => Math.max(low, Math.min(high, v)), spots = [];
        for (const o of others) {
            const ey = within(near(y, [o.y, o.y + o.h - me.h, o.y + (o.h - me.h) / 2]), o.y - me.h + 100, o.y + o.h - 100), ex = within(near(x, [o.x, o.x + o.w - me.w, o.x + (o.w - me.w) / 2]), o.x - me.w + 100, o.x + o.w - 100);
            const dx = (x + me.w / 2 - o.x - o.w / 2) / (me.w + o.w), dy = (y + me.h / 2 - o.y - o.h / 2) / (me.h + o.h), sideways = Math.abs(dx) >= Math.abs(dy);
            spots.push([o.x - me.w, ey, sideways && dx < 0], [o.x + o.w, ey, sideways && dx >= 0], [ex, o.y - me.h, !sideways && dy < 0], [ex, o.y + o.h, !sideways && dy >= 0]);
        }
        const free = spots.map(s => [Math.round(s[0]), Math.round(s[1]), s[2]]).filter(s => others.every(o => s[0] + me.w <= o.x || s[0] >= o.x + o.w || s[1] + me.h <= o.y || s[1] >= o.y + o.h));
        if (!free.length) return;
        const at = free.sort((a, b) => Math.hypot(a[0] - x, a[1] - y) * (a[2] ? 1 : 4) - Math.hypot(b[0] - x, b[1] - y) * (b[2] ? 1 : 4))[0];
        store(next.map(m => m.name === name ? Object.assign({}, m, { x: at[0], y: at[1] }) : m));
    }
    function sizes(m) { return m.modes.map(o => o.size).filter((v, i, all) => all.indexOf(v) === i).sort((a, b) => b.split("x")[0] - a.split("x")[0] || b.split("x")[1] - a.split("x")[1]); }
    // one per rounded rate, the fastest of them first
    function rates(m, size) { const l = m.modes.filter(o => o.size === size).map(o => o.hz).sort((a, b) => b - a); return l.filter((v, i) => l.findIndex(o => Math.round(o) === Math.round(v)) === i || v === m.hz); }
    // Hyprland takes a scale (in steps of 1/120) only if it gives whole pixels: the nearest such one to each of the usual
    function scales(m) {
        const [w, h] = m.size.split("x").map(Number), out = [];
        for (const want of [1, 1.25, 1.5, 1.75, 2, 2.5, 3]) {
            if (w / want < 800) continue;
            for (let d = 0; d <= 14; d++) {
                const k = [want * 120 - d, want * 120 + d].find(n => w * 120 % n === 0 && h * 120 % n === 0);
                if (k) { const s = Number((k / 120).toFixed(4)); if (out.indexOf(s) < 0) out.push(s); break; }
            }
        }
        if (out.indexOf(m.scale) < 0) out.push(m.scale);
        return out.sort((a, b) => a - b);
    }

    // ---------------- trying ----------------
    property bool trying: false
    property int secs: 0
    property var was: []                // the monitors before
    property var wasSaved: undefined    // and what the file said
    function remember(saved) { was = live; wasSaved = saved; }
    function ask() { secs = 15; trying = true; look(); }
    function keep() { trying = false; look(); }
    function revert() {
        if (!trying) return;
        trying = false;
        const s = Object.assign({}, Config.saved);
        if (wasSaved) s.displays = wasSaved; else delete s.displays;
        Config.saved = s; Config.replace("displays", wasSaved); Config.write();
        back.command = ["hyprctl", "eval", was.map(m => "hl.monitor({ output = \"" + m.name + "\", mode = \"" + m.size + "@" + m.hz + "\", position = \"" + m.x + "x" + m.y + "\", scale = " + m.scale + ", transform = " + m.turn + " })").join("; ")];
        back.running = true;
    }
    Process { id: back; onExited: root.look() }
    Timer { interval: 1000; repeat: true; running: root.trying; onTriggered: if (--root.secs <= 0) root.revert() }
}
