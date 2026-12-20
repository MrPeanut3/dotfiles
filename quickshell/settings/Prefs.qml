pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// What the Settings window shows: the page, and the one popup and the one dropdown inside the window.
//   qs -c hyprland-config ipc call settings open [page]
Singleton {
    id: root
    property bool open: false
    property string page: "internet"
    property var popup: null        // { component, props }: shown by SettingsWindow over the page, never a window of its own
    property var menu: null         // { anchor, options, current, picked }: the open dropdown

    // id, name, icon, what the search also finds it by; a string starts a group
    readonly property var pages: [
        "Connections",
        ["internet", "Network", "wifi-high", "internet wifi wi-fi network ethernet cable password"],
        ["bluetooth", "Bluetooth", "bluetooth", "headphones pair device"],
        "Devices",
        ["display", "Display", "monitor", "screen resolution refresh rate hz scale orientation rotate primary night light color colour temperature"],
        ["sound", "Sound", "speaker-high", "volume microphone output input audio"],
        ["input", "Mouse & keyboard", "mouse", "input layout language pointer speed acceleration natural scrolling touchpad num lock repeat"],
        ["keybinds", "Keybinds", "keyboard", "shortcuts keys super hotkeys keyboard assign bind"],
        "Desktop",
        ["appearance", "Appearance", "palette", "wallpaper colours blur transparency animations theme"],
        ["notifications", "Notifications", "bell", "do not disturb popups"],
        ["power", "Lock & power", "lock", "screen saver sleep suspend idle password"],
        ["apps", "Applications", "app-window", "apps default browser terminal files autostart startup"],
        "System",
        ["extras", "Extras", "puzzle-piece", "optional features add-ons"],
        ["about", "About", "info", "version update system"]
    ]
    readonly property var names: pages.filter(p => typeof p !== "string").map(p => p[0])
    function matching(search) {
        const q = search.trim().toLowerCase();
        return !q ? pages : pages.filter(p => typeof p !== "string" && (p[1] + " " + p[3]).toLowerCase().indexOf(q) >= 0);
    }

    function go(to) { popup = null; menu = null; page = to; }
    function show(component, props) { menu = null; popup = { component: component, props: props || {} }; }
    function hide() { menu = null; popup = null; }

    // changes wait until they are saved: pages that work change Appearance and Shortcuts, which keep what is saved and what is changed
    readonly property var dirty: [["keybinds", Shortcuts.dirty], ["appearance", Appearance.dirty]].filter(x => x[1]).map(x => pages.find(p => p[0] === x[0])[1])
    readonly property bool busy: Shortcuts.busy || Appearance.busy
    function save() { Shortcuts.commit(); Appearance.commit(); }
    function discard() { Shortcuts.discard(); Appearance.discard(); }
    signal unsaved()                // the window should ask what to do with them
    function reopen() { const p = page; open = false; page = p; open = true; Qt.callLater(unsaved); }
    function close() { if (dirty.length) unsaved(); else open = false; }

    // SKETCH: choices are only remembered while the window is open. Later get/set read and write the settings file.
    property var chosen: ({})
    onOpenChanged: if (!open) { hide(); chosen = {}; }
    function get(key, start) { return chosen[key] === undefined ? start : chosen[key]; }
    function set(key, value) { const c = Object.assign({}, chosen); c[key] = value; chosen = c; }

    IpcHandler {
        target: "settings"
        function open(page: string): void { if (root.names.indexOf(page) >= 0) root.go(page); root.open = true; }
        function close(): void { root.close(); }
    }
}
