pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The 5 colours, from the wallpaper or picked in Settings, through bin/palette.py (bin/hc-wallpaper), plus the sizes and motion.
// Between soft and brutalist: square floating panels with a 2 px off-white outline, see-through with blur
// behind (Hyprland layer rule), sentence case in a friendly sans, and everything that changes eases instead
// of snapping (a new wallpaper's colours fade in too).
Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/hyprland-config"

    property color bg: "#141313"
    property color fg: "#e5e2e1"
    property color muted: "#8e9192"
    property color accent: "#c7c6c6"
    property color accentFg: "#2f3131"
    property color outline: "#e5e2e1"
    Behavior on outline { ColorAnimation { duration: 600 } }
    Behavior on bg { ColorAnimation { duration: 600 } }
    Behavior on fg { ColorAnimation { duration: 600 } }
    Behavior on muted { ColorAnimation { duration: 600 } }
    Behavior on accent { ColorAnimation { duration: 600 } }
    Behavior on accentFg { ColorAnimation { duration: 600 } }

    // derived colours
    readonly property color surface: Qt.rgba(bg.r + (accent.r - bg.r) * 0.06, bg.g + (accent.g - bg.g) * 0.06, bg.b + (accent.b - bg.b) * 0.06, Appearance.windows.blur ? 0.80 : 0.96)   // panel fill, leaning to the accent (blur shows through)
    readonly property color raised: Qt.rgba(accent.r, accent.g, accent.b, 0.09)         // cards and tracks inside a panel
    readonly property color hover: Qt.rgba(accent.r, accent.g, accent.b, 0.16)          // a row under the mouse
    readonly property color line: Qt.rgba(outline.r, outline.g, outline.b, 0.22)           // borders and dividers
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, 0.22)

    readonly property string font: "Rubik"
    readonly property string mono: "JetBrainsMono Nerd Font Mono"
    readonly property int rule: 1          // divider width inside a panel
    readonly property int outlineW: 2      // outline round panels, the bar and tooltips
    readonly property int bar: 34          // the bar's own height
    readonly property int gap: 8           // space around the bar and between floating panels
    readonly property int barZone: bar + gap               // what the bar keeps free at the top of the screen
    readonly property int top: barZone + gap               // where panels start, under the bar
    readonly property int pad: 16
    readonly property int radius: 0        // panels (blocky since 2026-11-30; was 14)
    readonly property int radiusSm: 0      // rows, cells, buttons inside a panel (was 9)
    readonly property int radiusXs: 0      // (was 5)

    // motion (ms), at the speed picked in Settings; 0 with animations off. Hover and colour changes are fast, sizes and moves medium, big things slow.
    readonly property int fast: Math.round(140 * Appearance.pace)
    readonly property int med: Math.round(240 * Appearance.pace)
    readonly property int slow: Math.round(380 * Appearance.pace)

    FileView {
        path: root.stateDir + "/colours.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const c = JSON.parse(text());
                root.bg = c.bg; root.fg = c.fg; root.muted = c.muted;
                root.accent = c.accent; root.accentFg = c.onAccent; root.outline = c.outline || c.fg;
            } catch (e) {}
        }
    }
}
