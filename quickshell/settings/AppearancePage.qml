import QtQuick
import qs

// The wallpaper (colours follow it) and how windows look.
Page {
    title: "Appearance"
    hint: "Wallpaper, window effects and animations"
    Group {
        title: "Wallpaper"
        Line { icon: "palette"; title: "Wallpaper Studio"; hint: "Browse and manage wallpapers"; clickable: true; onClicked: Shell.openStudio("")
            Icon { name: "caret-right"; size: 12; color: Theme.muted } }
        Line { title: "Colour palette"; hint: "Generated from the wallpaper"
            Repeater { model: [Theme.bg, Theme.muted, Theme.accent, Theme.fg]
                Rectangle { required property color modelData; width: 24; height: 24; color: modelData; border.width: 1; border.color: Theme.line } } }
    }
    Group {
        title: "Windows"
        Line { title: "Inactive window transparency"; Amount { key: "inactive"; start: 0.16; from: 0; to: 0.5; step: 0.01; say: v => Math.round(v * 100) + " %" } }
        Line { title: "Background blur"; hint: "Disable to improve performance"; Toggle { key: "blur"; start: true } }
        Line { title: "Window shadows"; Toggle { key: "shadow"; start: true } }
        Line { title: "Corner radius"; Amount { key: "round"; start: 0; from: 0; to: 20; step: 1; say: v => v + " px" } }
    }
    Group {
        title: "Animations"
        Line { title: "Enable animations"; Toggle { key: "anim"; start: true } }
        Line { title: "Animation speed"; off: !Prefs.get("anim", true); Amount { key: "animSpeed"; start: 1; from: 0.5; to: 2; step: 0.1; say: v => v.toFixed(1) + "×" } }
    }
}
