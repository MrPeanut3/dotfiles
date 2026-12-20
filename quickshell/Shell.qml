pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Which panel is open, and on which monitor. Every panel hangs from that monitor's bar.
// Hyprland binds call these over IPC:  qs -c hyprland-config ipc call shell <function> [arg]
Singleton {
    id: root

    property string open: ""          // "", launcher, power, wallpaper (quick access), picker (the old one), overview, keys, screenshot, or a menu (below)
    readonly property bool menu: ["clock", "system", "notifications", "volume", "brightness", "tray"].indexOf(open) >= 0
    property string screenName: ""    // monitor the open panel shows on
    property bool studio: false       // Wallpaper Studio's window (a window, not a panel: it stays while panels open and close)
    property string studioScreen: ""  // the monitor it starts out managing
    function openStudio(onScreen) { root.studioScreen = onScreen || root.focusedScreen; root.close(); root.studio = true; }
    property bool music: false        // the Music app's window (Spotify and sound), also a real window
    property string launcherMode: "APPS"
    readonly property bool dnd: Config.now("notify").dnd      // do not disturb: notifications go straight to the history
    function setDnd(on) { Config.put("notify", { dnd: on }); }
    property var trayItem: null       // the tray app whose menu is open (open === "tray")
    property var bars: ({})           // monitor name -> its bar window, so clicks on the bar don't close panels

    function grabWindows(panel) { return [panel].concat(Object.values(root.bars).filter(b => b)); }

    readonly property string focusedScreen: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : (Quickshell.screens.length ? Quickshell.screens[0].name : "")
    readonly property var targetScreen: {
        for (const s of Quickshell.screens) if (s.name === root.screenName) return s;
        return Quickshell.screens.length ? Quickshell.screens[0] : null;
    }

    function show(what, onScreen) {
        root.screenName = onScreen || root.focusedScreen;
        root.open = what;
    }
    function toggle(what, onScreen) {
        if (root.open === what && (!onScreen || onScreen === root.screenName)) root.close();
        else root.show(what, onScreen);
    }
    function close() { root.open = ""; }
    function tray(item, onScreen) {
        if (root.open === "tray" && root.trayItem === item && onScreen === root.screenName) { root.close(); return; }
        root.trayItem = item;
        root.show("tray", onScreen);
    }
    function launch(mode) {
        if (root.open === "launcher" && root.launcherMode === mode) { root.close(); return; }
        root.launcherMode = mode;
        root.show("launcher");
    }

    // Print / Shift+Print: open the overlay, switch it to the other kind, or close it. Shift+Print while
    // recording stops the recording.
    function capture(video) {
        if (video && Record.active) Record.stop();
        else if (root.open !== "screenshot") Shot.start(video);
        else if (Shot.video !== video) Shot.video = video;
        else root.close();
    }

    IpcHandler {
        target: "shell"
        function launcher(mode: string): void { root.launch(mode ? mode.toUpperCase() : "APPS"); }
        function toggle(what: string): void {
            if (what === "control") what = "notifications";
            if (what === "screenshot" || what === "record") root.capture(what === "record");
            else root.toggle(what);
        }
        function close(): void { root.close(); }
        // Wallpaper Studio (its launcher entry)
        function studio(): void { root.openStudio(""); }
        // Music (Super+U and its launcher entry): opens it, or closes it when it's already open
        function music(): void { root.close(); root.music = !root.music; }
        // Super+Shift+scroll: zoom the focused monitor's live fractal out / back in; reset
        function fzoom(what: string): void { FractalZoom.move(what, ""); }
        function fzoomLevel(): string { return FractalZoom.describe(""); }
        // the live fractals' own motion: toggle, off, on or a speed (kept)
        function fmotion(what: string): string { return Effects.motion(what); }
        function saver(): void { Saver.start(); }
        function lock(): void { Lock.lock(); }
        function dnd(): void { root.setDnd(!root.dnd); }
        function stealth(): void { Stealth.toggle(); }
    }
}
