pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CPU, RAM, GPU, disk and network, read every 2 s. The GPU and the disk need a program each time (nvidia-smi, df), so those two are
// only read while they show. `shown` is the stat on the bar; a double click moves to the next one.
Singleton {
    id: root
    property var now: ({ cpu: 0, ram: null, gpu: null, disk: null, net: null })
    property int shown: 0
    readonly property var keys: ["cpu", "ram", "gpu", "disk", "net"]
    readonly property string key: keys[shown]
    readonly property bool slow: key === "gpu" || key === "disk" || Shell.open === "system"
    onSlowChanged: if (slow) programs.running = true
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

    // ---- reading ----
    function put(values) { root.now = Object.assign({}, root.now, values); }
    function usage(used, total) { return { pct: total ? Math.round(100 * used / total) : 0, used, total }; }
    Timer {
        interval: 2000; repeat: true; running: true
        onTriggered: { stat.reload(); mem.reload(); route.reload(); if (root.slow) programs.running = true; }
    }

    // busy and total jiffies since the last reading; idle and iowait count as not busy
    property var cpuWas: [0, 0]
    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            const f = text().split("\n", 1)[0].trim().split(/\s+/).slice(1, 9).map(Number), all = f.reduce((a, b) => a + b, 0), busy = all - f[3] - f[4];
            const [b, a] = root.cpuWas;
            root.cpuWas = [busy, all];
            if (all > a) root.put({ cpu: Math.round(100 * (busy - b) / (all - a)) });
        }
    }
    FileView {
        id: mem
        path: "/proc/meminfo"
        onLoaded: { const kb = k => 1024 * text().match(new RegExp("^" + k + ":\\s+(\\d+)", "m"))[1], total = kb("MemTotal"); root.put({ ram: root.usage(total - kb("MemAvailable"), total) }); }
    }

    // the network: the default route with the lowest metric, then that interface's counters
    property string iface: ""
    property bool wifi: false
    property real link: 0           // bytes per second; 0 on wifi, which doesn't report one
    property real peak: 0
    property var netWas: null       // { at, down, up }
    onIfaceChanged: { wifi = false; link = 0; peak = 0; netWas = null; }
    FileView {
        id: route
        path: "/proc/net/route"
        onLoaded: {
            const best = text().split("\n").slice(1).map(l => l.split(/\s+/)).filter(f => f.length > 7 && f[1] === "00000000").sort((a, b) => a[6] - b[6])[0];
            root.iface = best ? best[0] : "";
            if (best) dev.reload(); else root.put({ net: null });
        }
    }
    FileView { path: root.iface ? "/sys/class/net/" + root.iface + "/uevent" : ""; onLoaded: root.wifi = text().includes("DEVTYPE=wlan") }
    FileView { path: root.iface && !root.wifi ? "/sys/class/net/" + root.iface + "/speed" : ""; printErrors: false; onLoaded: root.link = Math.max(0, parseInt(text()) || 0) * 125000 }
    FileView {
        id: dev
        path: "/proc/net/dev"
        onLoaded: {
            const line = text().split("\n").find(l => l.trim().startsWith(root.iface + ":"));
            if (!root.iface || !line) return;
            const f = line.split(":")[1].trim().split(/\s+/).map(Number), is = { at: Date.now(), down: f[0], up: f[8] }, was = root.netWas;
            const per = k => was && is.at > was.at ? Math.max(0, Math.round((is[k] - was[k]) * 1000 / (is.at - was.at))) : 0, down = per("down"), up = per("up");
            root.netWas = is;
            root.peak = Math.max(root.peak, down, up);
            const top = root.link || root.peak;     // the link speed, or the fastest seen when there is none
            root.put({ net: { wifi: root.wifi, iface: root.iface, down, up, pct: top ? Math.min(100, Math.round(100 * Math.max(down, up) / top)) : 0 } });
        }
    }

    // used and free bytes on / (as df counts: without the blocks kept for root), then the GPU's load and memory
    Process {
        id: programs
        running: true
        command: ["sh", "-c", "df -B1 --output=used,avail / | tail -n1; timeout 5 nvidia-smi --query-gpu=utilization.gpu,memory.used,memory.total --format=csv,noheader,nounits 2>/dev/null | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [d, g] = text.split("\n"), disk = d.trim().split(/\s+/).map(Number), gpu = (g || "").split(",").map(Number);
                root.put({ disk: root.usage(disk[0], disk[0] + disk[1]), gpu: gpu.length === 3 && gpu.every(isFinite) ? { pct: gpu[0], used: gpu[1] * 1048576, total: gpu[2] * 1048576 } : null });
            }
        }
    }
}
