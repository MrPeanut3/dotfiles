pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CPU, RAM, GPU, disk and network, every 2 s from data/stats.py.
// `shown` is the stat on the bar; a double click moves to the next one.
Singleton {
    id: root
    property var now: ({ cpu: 0, ram: null, gpu: null, disk: null, net: null })
    property int shown: 0
    readonly property var keys: ["cpu", "ram", "gpu", "disk", "net"]
    readonly property string key: keys[shown]
    function next() { root.shown = (root.shown + 1) % keys.length; }

    function icon(k) { return { cpu: "cpu", ram: "memory", gpu: "graphics-card", disk: "hard-drive" }[k] || (now.net && now.net.wifi ? "wifi-high" : "network"); }
    function name(k) { return k === "net" ? (now.net && now.net.wifi ? "Wi-Fi" : "Network") : k === "disk" ? "Disk" : k.toUpperCase(); }
    function pct(k) {
        if (k === "cpu") return now.cpu;
        return now[k] ? now[k].pct : 0;
    }
    // bytes per second, at most 4 characters: 0K, 12K, 999K, 1.2M, 118M
    function rate(b) {
        if (b < 999500) return Math.round(b / 1000) + "K";
        const m = b / 1e6;
        return (m < 9.95 ? m.toFixed(1) : Math.round(m)) + "M";
    }
    function gb(b) { return (b / Math.pow(2, 30)).toFixed(b < 100 * Math.pow(2, 30) ? 1 : 0); }
    // the short value on the bar
    function value(k) {
        if (k === "net") return now.net ? rate(now.net.down) + " down · " + rate(now.net.up) + " up" : "Offline";
        if (k !== "cpu" && !now[k]) return "n/a";
        return pct(k) + "%";
    }
    // the longer line in the list
    function detail(k) {
        if (k === "cpu") return "all cores";
        if (k === "net") return now.net ? "down " + rate(now.net.down) + "B/s · up " + rate(now.net.up) + "B/s · " + now.net.iface : "not connected";
        const s = now[k];
        if (!s) return "not available";
        return gb(s.used) + " of " + gb(s.total) + " GiB" + (k === "gpu" ? " video memory" : k === "disk" ? " on /" : "");
    }

    Process {
        id: proc
        running: true
        command: ["python3", Quickshell.shellDir + "/data/stats.py"]
        stdout: SplitParser { onRead: line => { try { root.now = JSON.parse(line); } catch (e) { console.warn("stats:", e); } } }
        onExited: restart.start()
    }
    Timer { id: restart; interval: 5000; onTriggered: proc.running = true }
}
