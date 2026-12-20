import QtQuick
import qs

// The wallpaper (colours follow it) and how windows look.
Page {
    title: "Appearance"
    hint: "Every colour comes from the wallpaper"
    Group {
        title: "Wallpaper"
        Line { icon: "palette"; title: "Wallpaper Studio"; hint: "Pictures, fractals and gardens"; clickable: true; onClicked: Shell.openStudio("")
            Icon { name: "caret-right"; size: 12; color: Theme.muted } }
        Line { title: "Colours in use"
            Repeater { model: [Theme.bg, Theme.muted, Theme.accent, Theme.fg]
                Rectangle { required property color modelData; width: 24; height: 24; color: modelData; border.width: 1; border.color: Theme.line } } }
    }
    Group {
        title: "Windows"
        Line { title: "See-through when not in use"; Amount { key: "inactive"; start: 0.16; from: 0; to: 0.5; step: 0.01; say: v => Math.round(v * 100) + " %" } }
        Line { title: "Blur behind"; hint: "Off is easier on a weak graphics card"; Toggle { key: "blur"; start: true } }
        Line { title: "Shadows"; Toggle { key: "shadow"; start: true } }
        Line { title: "Round corners"; Amount { key: "round"; start: 0; from: 0; to: 20; step: 1; say: v => v + " px" } }
    }
    Group {
        title: "Movement"
        Line { title: "Animations"; Toggle { key: "anim"; start: true } }
        Line { title: "Speed"; off: !Prefs.get("anim", true); Amount { key: "animSpeed"; start: 1; from: 0.5; to: 2; step: 0.1; say: v => v.toFixed(1) + "×" } }
    }
}
