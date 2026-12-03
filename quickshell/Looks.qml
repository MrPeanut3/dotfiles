pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Each wallpaper's own settings (how it is placed, its colours, its ASCII version), set in Wallpaper Studio. They live in
// ~/.config/hyprland-config/wallpapers/library.json; only bin/hc-library writes it, one command at a time. A change shows at once.
Singleton {
    id: root
    readonly property string script: Quickshell.env("HOME") + "/.local/bin/hc-library"
    property var entries: ({})
    property var queue: []                  // commands waiting: { args, path, group, values }
    property string busy: ""                // path being turned into ASCII
    property string error: ""
    signal saved()                          // everything waiting has been written

    // keep the same as DEFAULTS in bin/hc-library
    readonly property var defaults: ({
        view: { mode: "fill", x: 0, y: 0, zoom: 1, flipH: false, flipV: false, rotate: 0, blur: 0, dim: 0, sat: 1 },
        colours: { accent: "", base: "auto" },
        ascii: { on: false, cell: "6x12", style: "match", gain: 1.7, parallax: 0.12, pack: "" },
        play: { rate: 1, mute: true }
    })
    function isVideo(path) { return /\.(mp4|webm|mkv|mov)$/i.test(path); }
    function group(path, name) { const e = entries[path]; return Object.assign({}, defaults[name], e && e[name] ? e[name] : {}); }
    // the ASCII pack an image is shown as ("" = shown as the image)
    function packOf(path) { const a = group(path, "ascii"); return a.on && a.pack ? a.pack : ""; }

    function remember(path, name, values) {
        const all = Object.assign({}, entries), e = Object.assign({}, all[path] || {});
        e[name] = Object.assign({}, e[name] || {}, values);
        all[path] = e;
        entries = all;
    }
    function set(path, name, values) {
        remember(path, name, values);
        const last = queue[queue.length - 1];       // a dragged slider: only the newest value is worth writing
        if (last && last.path === path && last.group === name) {
            const merged = Object.assign({}, last.values, values);
            queue = queue.slice(0, -1).concat([{ path: path, group: name, values: merged, args: [script, "set", path, name, JSON.stringify(merged)] }]);
        } else queue = queue.concat([{ path: path, group: name, values: values, args: [script, "set", path, name, JSON.stringify(values)] }]);
        rest.restart();
    }
    function convert(path) {
        if (queue.some(q => q.convert && q.path === path)) queue = queue.filter(q => !(q.convert && q.path === path));
        queue = queue.concat([{ path: path, convert: true, args: [script, "ascii", path] }]);
        rest.restart();
    }
    function run(args) { queue = queue.concat([{ args: args }]); next(); }
    function next() {
        if (writer.running || !queue.length) return;
        const q = queue[0];
        queue = queue.slice(1);
        writer.job = q;
        busy = q.convert ? q.path : "";
        writer.command = q.args;
        writer.running = true;
    }

    Timer { id: rest; interval: 200; onTriggered: root.next() }
    Process {
        id: writer
        property var job: null
        stderr: StdioCollector { id: why }
        onExited: code => {
            const job = writer.job;
            root.busy = "";
            root.error = code === 0 ? "" : why.text.trim().split("\n").pop();
            if (job && job.group === "colours") Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hc-wallpaper", "--recolour"]);
            Qt.callLater(() => {
                if (root.queue.length) root.next();
                else { file.reload(); if (job && (job.convert || job.group === "ascii")) Library.reload(); root.saved(); }
            });
        }
    }
    FileView {
        id: file
        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/hyprland-config/wallpapers/library.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            if (writer.running || root.queue.length) return;        // what is being changed here is newer
            try { root.entries = JSON.parse(text()); } catch (e) {}
        }
    }
}
