import QtQuick
import Quickshell
import "settings"

// Only the Settings window, next to the desktop that is running:  qs -p ~/dotfiles-settings/quickshell/settings-preview.qml
ShellRoot {
    LazyLoader { active: Prefs.open; SettingsWindow {} }
    Component.onCompleted: Prefs.open = true
    Connections { target: Prefs; function onOpenChanged() { if (!Prefs.open) Qt.callLater(Qt.quit); } }
}
