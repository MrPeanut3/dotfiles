pragma Singleton
import QtQuick
import Quickshell

// The keyboard shortcuts as people read them: [group, [[keys, what it does], ...]]. Shown by the key sheet (Super+/) and Settings.
// The binds themselves are in ../hypr/hyprland.lua and ../hypr/canvas.lua.
Singleton {
    readonly property var groups: [
        ["Windows", [[["Super", "C"], "Close"], [["Super", "F"], "Enlarge"], [["Super", "Alt", "F"], "Fullscreen"], [["Super", "A"], "Hide / bring back"], [["Super", "Drag"], "Move"],
                     [["Super", "Right drag"], "Resize"], [["Super", "Side front"], "Grow 1.2×"], [["Super", "Side rear"], "Shrink"],
                     [["Alt", "Tab"], "Glide to the next window"], [["Super", "Q"], "Terminal"],
                     [["Super", "E"], "Files"], [["Super", "B"], "Browser"]]],
        ["Desktop", [[["Super", "Tab"], "Overview"], [["Super", "Arrows"], "Jump to the next window"],
                     [["Super", "Middle drag"], "Pan freely"], [["Super", "Scroll"], "Zoom while held"], [["Super", "Shift", "Scroll"], "Zoom the live fractal out / in"], [["Super", "H"], "Back to the start"]]],
        ["Shell", [[["Super", "Space"], "Launcher"], [["Super", "V"], "Clipboard"], [["Super", "."], "Emoji"],
                   [["Super", "N"], "Notifications"], [["Super", "W"], "Wallpaper"], [["Super", "L"], "Lock"],
                   [["Print"], "Screenshot"], [["Shift", "Print"], "Record screen / stop"], [["Super", "/"], "This sheet"]]]
    ]
}
