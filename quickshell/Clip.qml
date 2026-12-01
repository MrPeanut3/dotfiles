pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Clipboard history from cliphist (wl-paste --watch cliphist store runs at login).
Singleton {
    id: root
    property var items: []   // { id, text, name, sub }
    function refresh() { if (!list.running) list.running = true; }
    function copy(id) { Quickshell.execDetached(["sh", "-c", "cliphist decode " + id + " | wl-copy"]); }

    Process {
        id: list
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.items = text.split("\n").filter(l => l).slice(0, 200).map(l => {
                    const tab = l.indexOf("\t");
                    const id = l.slice(0, tab), t = l.slice(tab + 1);
                    const img = t.match(/^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/);
                    if (img) return { id, text: t, name: "IMAGE", sub: img[3] + " × " + img[4] + " " + img[2] };
                    return { id, text: t, name: t.replace(/\s+/g, " "), sub: "" };
                });
            }
        }
    }
}
