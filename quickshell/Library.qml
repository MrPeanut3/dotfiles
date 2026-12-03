pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Every wallpaper with its tags, colours and quick access mark (bin/hc-library). Used by Wallpaper Studio and the quick access menu.
Singleton {
    id: root
    readonly property string script: Quickshell.env("HOME") + "/.local/bin/hc-library"
    property var items: []
    property bool loaded: false
    property string error: ""

    // the tags and colours that can be filtered by
    readonly property var tags: [["ascii", "ASCII"], ["normal", "Normal"], ["live", "Live"]]
    readonly property var colours: [["red", "#e5484d"], ["orange", "#f7883b"], ["yellow", "#f5c542"], ["green", "#5bb85b"], ["teal", "#2fbfb0"],
                                    ["blue", "#3e82f7"], ["purple", "#9a5cf0"], ["pink", "#e8579f"], ["grey", "#9a9a9a"]]

    function reload() { if (scan.running) again = true; else scan.running = true; }
    property bool again: false

    // search is on the name; tags and colours: any of the picked ones (nothing picked = all)
    // kind: "wallpaper", "fractal", "garden" or "" (all)
    function filter(search, tagSet, colourSet, quickOnly, kind) {
        const q = search.trim().toLowerCase();
        return items.filter(i => (!kind || i.kind === kind) && (!quickOnly || i.quick) && (!q || i.name.toLowerCase().indexOf(q) >= 0)
            && (!tagSet.length || i.tags.some(t => tagSet.indexOf(t) >= 0))
            && (!colourSet.length || i.colours.some(c => colourSet.indexOf(c) >= 0)));
    }
    function find(path) { return items.find(i => i.path === path) || null; }
    function setQuick(path, on) {
        items = items.map(i => i.path === path ? Object.assign({}, i, { quick: on }) : i);     // at once; the script writes it
        Looks.run([script, "quick", path, on ? "on" : "off"]);       // one writer for the file
    }
    Process {
        id: scan
        command: [root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.items = JSON.parse(text); root.loaded = true; root.error = ""; } catch (e) { root.error = "Could not read the wallpapers (run ./install.sh?)"; } }
        }
        onExited: if (root.again) { root.again = false; Qt.callLater(root.reload); }
    }
}
