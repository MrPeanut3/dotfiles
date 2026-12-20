import QtQuick
import Quickshell
import "settings"

// Only the Settings window, next to the desktop that is running:  qs -p ~/dotfiles-settings/quickshell/settings-preview.qml
ShellRoot {
    LazyLoader { active: Prefs.open; SettingsWindow {} }
    // Wallpaper Studio belongs to the desktop that is running
    Connections { target: Shell; function onStudioChanged() { if (Shell.studio) { Shell.studio = false; Quickshell.execDetached(["qs", "-c", "hyprland-config", "ipc", "call", "shell", "studio"]); } } }
    // closed, and everything that was saved is applied
    property bool begun: false
    readonly property bool over: begun && !Prefs.open && !Prefs.busy
    onOverChanged: if (over) Qt.callLater(() => { if (over) Qt.quit(); })
    Component.onCompleted: { Prefs.open = true; begun = true; }
}
