import QtQuick
import Quickshell
import "settings"

// Only the Settings window, next to the desktop that is running:  qs -p ~/dotfiles-settings/quickshell/settings-preview.qml
ShellRoot {
    LazyLoader { active: Prefs.open; SettingsWindow {} }
    // Wallpaper Studio belongs to the desktop that is running
    Connections { target: Shell; function onStudioChanged() { if (Shell.studio) { Shell.studio = false; Quickshell.execDetached(["qs", "-c", "hyprland-config", "ipc", "call", "shell", "studio"]); } } }
    Component.onCompleted: Prefs.open = true
    Connections { target: Prefs; function onOpenChanged() { if (!Prefs.open) Qt.callLater(Qt.quit); } }
}
