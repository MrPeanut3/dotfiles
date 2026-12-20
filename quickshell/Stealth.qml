pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Wayland

// Extras > Stealth mode: the computer looks asleep (displays, keyboard lighting and sound off) while everything keeps running.
// Started from the power menu or a shortcut; any input after that ends it.
Singleton {
    id: root
    readonly property var set_: Config.now("stealth")
    readonly property bool ready: set_.on
    property bool active: false
    property bool unmute: false

    function toggle() { if (active) stop(); else start(); }
    function start() {
        if (!ready || active) return;
        active = true;
        Shell.close();
        if (set_.mute && Audio.ready && !Audio.muted) { unmute = true; Audio.toggleMute(); }
        if (set_.lock) Lock.lock();
        if (set_.lights) lights("--save set 0");
        if (set_.dark) off.start();
    }
    function stop() {
        if (!active) return;
        active = false;
        off.stop();
        if (set_.dark) Idle.power(true);
        if (set_.lights) lights("--restore");
        if (unmute) { unmute = false; if (Audio.muted) Audio.toggleMute(); }
    }
    function lights(how) { Quickshell.execDetached(["sh", "-c", "for d in /sys/class/leds/*kbd_backlight*; do [ -e \"$d\" ] && brightnessctl -q -d \"${d##*/}\" " + how + "; done"]); }
    Timer { id: off; interval: 400; onTriggered: Idle.power(false) }        // after the menu has faded

    // ends with input, once the hands are off the keyboard and mouse for two seconds
    Variants {
        model: root.active ? [1] : []
        IdleMonitor {
            required property int modelData
            property bool rested: false
            timeout: 2
            respectInhibitors: false
            onIsIdleChanged: { if (isIdle) rested = true; else if (rested) root.stop(); }
        }
    }
}
