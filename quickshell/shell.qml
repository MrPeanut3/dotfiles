//@ pragma UseQApplication
import QtQuick
import Quickshell
import "settings"

// hyprland-config: Lukas's soft Quickshell desktop: floating rounded panels, blur, everything eases. Every colour comes from the wallpaper.
ShellRoot {
    // what works without being seen: the night light's schedule, and what happens after a while without input
    readonly property var services: [NightLight, Idle, Stealth]

    Variants { model: Quickshell.screens; Wallpaper {} }
    Variants { model: Quickshell.screens; Bar {} }
    Variants { model: Saver.active ? Quickshell.screens : []; ScreenSaver {} }
    Popups {}
    LockScreen {}
    PolkitDialog {}

    LazyLoader { active: Shell.open === "launcher"; Launcher {} }
    LazyLoader { active: Shell.menu; Menu {} }
    LazyLoader { active: Shell.open === "power"; PowerMenu {} }
    LazyLoader { active: Shell.open === "overview"; Overview {} }
    LazyLoader { active: Shell.open === "keys"; KeySheet {} }
    LazyLoader { active: Shell.open === "wallpaper"; QuickWall {} }
    LazyLoader { active: Shell.open === "picker"; WallpaperPicker {} }
    LazyLoader { active: Shell.studio; Studio {} }
    LazyLoader { active: Prefs.open; SettingsWindow {} }
    LazyLoader { active: Shell.music; MusicApp {} }
    LazyLoader { active: Shell.open === "screenshot" && Shot.frozen !== ""; Screenshot {} }
}
