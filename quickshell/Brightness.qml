pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Screen brightness through bin/hc-brightness (monitors over DDC/CI, laptop backlights). Changes show at
// once; the helper is slow (DDC takes a few hundred ms), so only the latest value per screen is sent,
// one helper at a time, and a drag doesn't queue dozens of writes.
Singleton {
    id: root
    // [{id, output, name, kind, percent}], from `hc-brightness list`
    property var screens: []
    // just the ids; reassigned only when screens come or go, so a list of sliders isn't rebuilt mid-drag
    property var ids: []
    onScreensChanged: { const n = screens.map(s => s.id); if (n.join() !== ids.join()) ids = n; }
    readonly property bool available: screens.length > 0
    readonly property int percent: screens.length ? Math.round(screens.reduce((a, s) => a + s.percent, 0) / screens.length) : 0
    // bumps on every change made here, so the OSD can show
    property int changes: 0
    property var pending: ({})

    // the screen on a monitor (by output name), or null
    function on(output) { return screens.find(s => s.output === output) || null; }
    function byId(id) { return screens.find(s => s.id === id) || null; }
    function percentOn(output) { const s = on(output); return s ? s.percent : percent; }

    function set(id, p) {
        p = Math.max(0, Math.min(100, Math.round(p)));
        const list = screens.map(s => s.id === id ? Object.assign({}, s, { percent: p }) : s);
        if (JSON.stringify(list) === JSON.stringify(screens)) return;
        screens = list;
        const q = pending; q[id] = p; pending = q;
        changes++;
        // after this event, so setting every screen at once goes out as one write
        Qt.callLater(send);
    }
    function setAll(p) { for (const s of screens) set(s.id, p); }
    // every screen by d (they keep their difference)
    function nudge(d) { for (const s of screens) set(s.id, s.percent + d); }

    function refresh() { if (!lister.running) lister.running = true; }
    function send() {
        if (sender.running) return;
        const ids = Object.keys(pending);
        if (!ids.length) return;
        sender.command = ["hc-brightness", "set"].concat(...ids.map(id => [id, String(pending[id])]));
        pending = ({});
        sender.running = true;
    }

    Process {
        id: lister
        command: ["hc-brightness", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                // a write in flight would be undone by an older reading
                if (sender.running || Object.keys(root.pending).length) return;
                try { root.screens = JSON.parse(text); } catch (e) { console.warn("brightness:", e); }
            }
        }
    }
    Process {
        id: sender
        stderr: StdioCollector { onStreamFinished: if (text.trim()) console.warn(text.trim()) }
        onExited: root.send()
    }

    Component.onCompleted: refresh()
    // a monitor plugged in or out
    Connections { target: Quickshell; function onScreensChanged() { refreshLater.restart(); } }
    Timer { id: refreshLater; interval: 3000; onTriggered: root.refresh() }

    IpcHandler {
        target: "brightness"
        // the brightness keys: every screen up or down by 5 %
        function up(): void { root.nudge(5); }
        function down(): void { root.nudge(-5); }
        function set(p: int): void { root.setAll(p); }
        function get(): int { return root.percent; }
    }
}
