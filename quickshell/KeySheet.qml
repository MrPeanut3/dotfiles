import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// The keybind sheet (Super+/): a panel floating under the bar's middle. Any key or a click outside closes it.
// Three columns side by side; stacked on a narrow (vertical) monitor. Keys are drawn as little keycaps.
PanelWindow {
    id: win
    screen: Shell.targetScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hc-keys"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true }
    margins.top: Theme.top
    readonly property int colW: 380
    readonly property int cols: screen && screen.width < 3 * colW + 100 ? 1 : 3
    implicitWidth: cols * colW + panel.edge
    implicitHeight: panel.height
    color: "transparent"

    HyprlandFocusGrab { active: true; windows: Shell.grabWindows(win); onCleared: Shell.close() }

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

    Panel {
        id: panel
        inset: 10
        width: win.width
        height: 44 + grid.height + edge
        focus: true
        Keys.onPressed: Shell.close()

        Row {
            x: 8; height: 40; spacing: 8
            Icon { name: "keyboard"; anchors.verticalCenter: parent.verticalCenter; size: 20 }
            T { height: 40; text: "Keyboard shortcuts"; font.pixelSize: 16; font.weight: Font.Medium }
        }
        T { anchors.right: parent.right; anchors.rightMargin: 8; height: 40; text: "Press any key to close"; font.pixelSize: 12; color: Theme.muted }

        Grid {
            id: grid
            y: 44
            columns: win.cols
            Repeater {
                model: win.groups
                Item {
                    id: g
                    required property var modelData
                    required property int index
                    width: win.colW; height: 40 + (win.cols > 1 ? Math.max(...win.groups.map(x => x[1].length)) : g.modelData[1].length) * 40 + 8
                    Rectangle { anchors.fill: parent; anchors.margins: 4; radius: Theme.radiusSm; color: Theme.raised }
                    T { x: 18; y: 6; height: 34; text: g.modelData[0]; font.pixelSize: 12; font.weight: Font.Medium; color: Theme.muted }
                    Repeater {
                        model: g.modelData[1]
                        Item {
                            id: b
                            required property var modelData
                            required property int index
                            x: 18; y: 40 + index * 40
                            Row {
                                spacing: 4
                                Repeater {
                                    model: b.modelData[0]
                                    Rectangle {
                                        required property string modelData
                                        width: k.implicitWidth + 16; height: 28; radius: 0
                                        color: Theme.hover
                                        border.width: 1; border.color: Theme.line
                                        // a deeper bottom edge, like a keycap
                                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 3; radius: 0; color: Theme.line; z: -1 }
                                        T { id: k; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 11; font.weight: Font.Medium }
                                    }
                                }
                            }
                            T { x: 176; height: 28; text: b.modelData[1]; font.pixelSize: 13 }
                        }
                    }
                }
            }
        }
    }
}
