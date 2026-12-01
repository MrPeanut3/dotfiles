pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Screen recording (Shift+Print) with gpu-screen-recorder. The screenshot overlay picks what to record
// (Shot.video); Shift+Print again, or the red-dot cell on the bar, stops and saves it.
// HC_RECORDER overrides the command (for the headless test, where the real one can't capture).
Singleton {
    id: root
    property bool sound: true      // what the computer plays
    property bool mic: false
    readonly property bool active: wait.running || proc.running
    property int seconds: 0
    property string file: ""
    readonly property string length: Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0")
    readonly property string dir: Quickshell.env("HOME") + "/Videos/Recordings"

    // target: a monitor name, or "WxH+X+Y" in layout pixels
    function start(target) {
        if (root.active) return;
        root.file = root.dir + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + ".mp4";
        root.seconds = 0;
        const audio = [root.sound ? "default_output" : "", root.mic ? "default_input" : ""].filter(a => a).join("|");
        const rec = (Quickshell.env("HC_RECORDER") || "gpu-screen-recorder").split(" ");
        proc.command = ["sh", "-c", "mkdir -p \"$1\" && shift && exec \"$@\"", "sh", root.dir]
            .concat(rec, ["-w", target, "-f", "60", "-ac", "aac", "-v", "no"], audio ? ["-a", audio] : [], ["-o", root.file]);
        wait.restart();
    }
    // SIGINT makes the recorder finish the file
    function stop() { if (proc.running) proc.signal(2); else wait.stop(); }
    function notify(title, text) { Quickshell.execDetached(["notify-send", "-a", "Screen recording", title, text]); }

    Timer { id: wait; interval: 150; onTriggered: proc.running = true }   // the overlay is gone by then
    Timer { interval: 1000; repeat: true; running: proc.running; onTriggered: root.seconds++ }
    Process {
        id: proc
        stderr: StdioCollector { id: errors }
        onExited: code => {
            if (code === 0) root.notify("Recording saved", root.file.replace(Quickshell.env("HOME"), "~") + "  ·  " + root.length);
            else root.notify("Recording failed", errors.text.trim().split("\n").pop() || "The recorder exited with " + code);
        }
    }
}
