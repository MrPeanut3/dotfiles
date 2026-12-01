pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Which image each monitor shows. Written by bin/hc-wallpaper.
Singleton {
    id: root
    property var byScreen: ({})
    // HC_WALLPAPER: one wallpaper for every monitor, whatever the settings say (the test desktop uses it)
    readonly property string override: Quickshell.env("HC_WALLPAPER") || ""
    readonly property string dir: Quickshell.env("HC_WALLPAPER_DIR") || (Quickshell.env("HOME") + "/Pictures/Wallpapers")
    readonly property string script: Quickshell.env("HOME") + "/.local/bin/hc-wallpaper"

    // the monitor whose wallpaper sets the colours: HC_PRIMARY, ~/.config/hyprland-config/primary, or the first one
    property string chosen: ""
    readonly property string primary: Quickshell.env("HC_PRIMARY") || chosen || (Quickshell.screens.length ? Quickshell.screens[0].name : "")
    // a monitor without its own wallpaper shows the primary one's
    function of(name) {
        if (override) return override;
        if (byScreen[name]) return byScreen[name];
        if (byScreen[primary]) return byScreen[primary];
        const k = Object.keys(byScreen);
        return k.length ? byScreen[k[0]] : "";
    }
    function set(screenName, path) { Quickshell.execDetached([root.script, screenName, path]); }

    FileView {
        path: Quickshell.env("HOME") + "/.config/hyprland-config/primary"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.chosen = text().split("\n")[0].trim()
    }

    FileView {
        path: Theme.stateDir + "/wallpapers.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.byScreen = JSON.parse(text()); } catch (e) {} }
    }
}
