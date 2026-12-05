pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// The screen saver: after a while without input (or from the Effects page / `ipc call shell saver`) every window is covered by a live
// fractal slowly zooming in (a deep zoom dives to its bottom and comes back up) (ScreenSaver.qml). Any key, click or mouse move ends it.
// Anything playing holds it back: an idle inhibitor, or any MPRIS player that says Playing (`playerctl`; Firefox's YouTube, whose
// inhibit request doesn't reach Hyprland). While idle and held back it asks again every `recheckSecs`, so it starts once the video ends.
Singleton {
    id: root
    property bool active: false
    property bool idle: false           // the IdleMonitor's word: no input for saverMins
    property var packs: []              // every live fractal there is
    readonly property bool wanted: Effects.saverOn && !Lock.locked
    property int recheckSecs: 30

    // a monitor's own wallpaper if that is a live fractal, else one of the others
    function packFor(screenName) {
        const own = Wallpapers.of(screenName);
        if (/^(live|zoom)-/.test(own.split("/").pop())) return own;
        return packs.length ? packs[Math.floor(Math.random() * packs.length)] : "";
    }
    function start() {
        if (active || Lock.locked) return;
        scan.running = true;
    }
    function stop() { active = false; }

    // idle: start unless a player is playing; asked again by `recheck` while still idle
    function idleStart() {
        if (active || Lock.locked || playing.running) return;
        playing.running = true;
    }
    Process {
        id: playing
        command: ["playerctl", "-a", "-f", "{{status}}", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.idle) return;                                  // input came back while asking
                if (/^Playing$/m.test(text)) recheck.restart();
                else root.start();
            }
        }
        onExited: code => { if (code !== 0 && root.idle && !root.active) root.start(); }   // no player at all, or no playerctl
    }
    Timer { id: recheck; interval: root.recheckSecs * 1000; onTriggered: if (root.idle) root.idleStart() }

    Process {
        id: scan
        command: ["find", "-L", Wallpapers.dir, "-maxdepth", "2", "-type", "d", "(", "-name", "live-*.asciiwall", "-o", "-name", "zoom-*.asciiwall", ")"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.packs = text.split("\n").filter(p => p);
                if (root.packs.length) { Shell.close(); root.active = true; }      // no live fractal, no screen saver
            }
        }
    }

    // One monitor per setting, made anew when the minutes change: an IdleMonitor whose timeout is changed afterwards never reports
    // idle again (Quickshell 0.3.2, seen in the test desktop).
    Variants {
        model: root.wanted ? [Effects.saverMins] : []
        IdleMonitor {
            required property real modelData
            timeout: modelData * 60
            respectInhibitors: true
            onIsIdleChanged: {
                root.idle = isIdle;
                if (isIdle) root.idleStart();
                else { recheck.stop(); root.stop(); }
            }
        }
    }
    Connections { target: Lock; function onLockedChanged() { if (Lock.locked) root.stop(); } }
}
