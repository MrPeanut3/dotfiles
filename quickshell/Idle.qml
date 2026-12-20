pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// After a while without input: lock, turn the displays off, sleep (Settings > Lock & power; Config, "idle"). Anything playing holds
// them back, as with the screen saver. And the lock before the computer sleeps, however it was put to sleep (bin/hc-sleepwatch).
// Only the shell itself loads this (shell.qml), never the Settings window on its own.
Singleton {
    id: root
    readonly property var set_: Config.now("idle")
    property bool dark: false           // the displays were turned off here

    function power(on) { Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.dpms({ action = \"" + (on ? "on" : "off") + "\" })"]); }
    function act(what) {
        if (what === "lock") { if (!Lock.locked) Lock.lock(); }
        else if (what === "dark") { if (!Stealth.active) { dark = true; power(false); } }
        else if (what === "sleep") Quickshell.execDetached(["systemctl", "suspend"]);
    }

    component After: Item {
        id: a
        property string what
        property real mins
        property bool idle: false
        property int recheckSecs: 30
        // one monitor per setting, made anew when the minutes change (see Saver)
        Variants {
            model: a.mins > 0 ? [a.mins] : []
            IdleMonitor {
                required property real modelData
                timeout: modelData * 60
                respectInhibitors: true
                onIsIdleChanged: {
                    a.idle = isIdle;
                    if (isIdle) { playing.running = true; return; }
                    recheck.stop();
                    if (a.what === "dark" && root.dark) { root.dark = false; root.power(true); }
                }
            }
        }
        Process {
            id: playing
            command: ["sh", "-c", "playerctl -a -f '{{status}}' status 2>/dev/null | grep -qx Playing"]
            onExited: code => { if (!a.idle) return; if (code === 0) recheck.restart(); else root.act(a.what); }
        }
        Timer { id: recheck; interval: a.recheckSecs * 1000; onTriggered: if (a.idle) playing.running = true }
    }
    Item {
        After { what: "lock"; mins: root.set_.lock }
        After { what: "dark"; mins: root.set_.dark }
        After { what: "sleep"; mins: root.set_.sleep }
    }

    Process {
        id: watch
        running: root.set_.lockSleep
        command: [Config.bin + "hc-sleepwatch"]
        stdout: SplitParser { onRead: line => { if (line.trim() === "sleep" && root.set_.lockSleep && !Lock.locked) Lock.lock(); } }
    }
}
