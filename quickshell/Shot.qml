pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Screenshot state (Print). The screen is frozen with grim first, so the selection draws over a still image.
// Modes REGION / WINDOW / SCREEN; outputs COPY and SAVE (both can be on), EDIT opens it in satty.
// With `video` (Shift+Print) the same pick starts a screen recording instead (Record).
Singleton {
    id: root
    property string mode: "REGION"
    property bool copy: true
    property bool save: false
    property bool editNext: false   // EDIT: open the next capture in satty
    property bool video: false      // picking what to record
    property string frozen: ""     // path of the frozen screen, "" while grim runs
    readonly property string dir: Quickshell.env("HOME") + "/Pictures/Screenshots"
    readonly property string tmp: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/hc-shot.png"

    function start(video) {
        root.video = video;
        root.frozen = "";
        Shell.show("screenshot");
        grim.command = ["grim", "-o", Shell.screenName, root.tmp];
        grim.running = true;
    }
    // x, y, w, h in screen pixels; edit = open in satty afterwards
    function take(x, y, w, h, edit) {
        x = Math.round(x); y = Math.round(y); w = Math.round(w); h = Math.round(h);
        if (w < 2 || h < 2) return;
        if (root.video) {
            // only the part on this screen, in layout pixels
            const s = Shell.targetScreen;
            const left = Math.max(0, x), top = Math.max(0, y);
            const cw = Math.min(s.width, x + w) - left, ch = Math.min(s.height, y + h) - top;
            if (cw < 2 || ch < 2) return;
            Shell.close();
            Record.start(root.mode === "SCREEN" ? s.name : cw + "x" + ch + "+" + (s.x + left) + "+" + (s.y + top));
            return;
        }
        const name = root.dir + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + ".png";
        const out = root.save || edit ? name : (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/hc-shot-cut.png";
        let sh = "mkdir -p \"$4\" && magick \"$1\" -crop \"$2\" +repage \"$3\"";
        if (root.copy) sh += " && wl-copy --type image/png < \"$3\"";
        if (edit) sh += " && satty --filename \"$3\" --output-filename \"$3\"";
        Shell.close();
        Quickshell.execDetached(["sh", "-c", sh, "sh", root.tmp, w + "x" + h + "+" + x + "+" + y, out, root.dir]);
    }

    Process { id: grim; onExited: code => { if (code === 0) root.frozen = root.tmp; else Shell.close(); } }
}
