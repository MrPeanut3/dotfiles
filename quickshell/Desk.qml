pragma Singleton
import QtQuick
import Quickshell

// hypr-canvas, the daemon that pans the endless desktop (../hypr/canvas.lua starts it).
// HC_CANVAS overrides the command (the headless test runs its own daemon).
Singleton {
    readonly property string cmd: Quickshell.env("HC_CANVAS") || (Quickshell.env("HOME") + "/.local/bin/hypr-canvas")
    function run(args) { Quickshell.execDetached(cmd.split(" ").concat(args)); }
    // pan the view by a vector, in screen pixels
    function panBy(dx, dy) {
        dx = Math.round(dx); dy = Math.round(dy);
        if (dx) run(["pan", dx > 0 ? "right" : "left", String(Math.abs(dx))]);
        if (dy) run(["pan", dy > 0 ? "down" : "up", String(Math.abs(dy))]);
    }
}
