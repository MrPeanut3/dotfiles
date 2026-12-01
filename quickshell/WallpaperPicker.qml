import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// The wallpaper picker (Super+W): floats under the bar's middle. Rounded thumbnails of ~/Pictures/Wallpapers
// (the picked one lifts and gets an accent ring; the wheel scrolls), and the 5 colours it will make.
// A double click or Enter sets it on this monitor.
PanelWindow {
    id: win
    screen: Shell.targetScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hc-wallpaper-picker"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true }
    margins.top: Theme.top
    readonly property int tw: 288
    readonly property int th: 162
    readonly property int cols: 3
    readonly property int rows: 2
    implicitWidth: cols * tw + (cols + 1) * 16 + 2 * Theme.outlineW
    implicitHeight: 44 + rows * (th + 16) + 4 + 110 + 2 * Theme.outlineW
    color: "transparent"

    HyprlandFocusGrab { active: true; windows: Shell.grabWindows(win); onCleared: Shell.close() }

    property var files: []
    property int sel: 0
    property var palette: null    // { bg, fg, muted, accent, onAccent } of the selected image
    readonly property string current: Wallpapers.of(Shell.screenName)

    function set() {
        const f = files[sel];
        if (!f) return;
        Wallpapers.set(Shell.screenName, f);
        Shell.close();
    }

    Process {
        running: true
        // images, and ASCII wallpaper packs (folders ending in .asciiwall, not looked into)
        command: ["sh", "-c", "find -L \"$1\" -maxdepth 2 \\( -type d -iname '*.asciiwall' -print -prune \\) -o \\( -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) -print \\) | sort", "sh", Wallpapers.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                win.files = text.split("\n").filter(l => l);
                win.sel = Math.max(0, win.files.indexOf(win.current));
            }
        }
    }

    // the palette the selected image will make (same steps as bin/hc-wallpaper, without applying it)
    onSelChanged: preview.restart()
    onFilesChanged: preview.restart()
    Timer { id: preview; interval: 150; onTriggered: if (win.files[win.sel]) { pal.command = [Quickshell.env("HOME") + "/.local/bin/hc-palette", win.files[win.sel].endsWith(".asciiwall") ? win.files[win.sel] + "/source.png" : win.files[win.sel]]; pal.running = true; } }
    Process {
        id: pal
        stdout: StdioCollector {
            onStreamFinished: { try { win.palette = JSON.parse(text); } catch (e) { win.palette = null; } }
        }
    }

    Panel {
        anchors.fill: parent
        inset: 0
        focus: true
        Keys.onPressed: e => {
            const n = win.files.length;
            if (e.key === Qt.Key_Escape) Shell.close();
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.set();
            else if (e.key === Qt.Key_Right) win.sel = Math.min(n - 1, win.sel + 1);
            else if (e.key === Qt.Key_Left) win.sel = Math.max(0, win.sel - 1);
            else if (e.key === Qt.Key_Down) win.sel = Math.min(n - 1, win.sel + win.cols);
            else if (e.key === Qt.Key_Up) win.sel = Math.max(0, win.sel - win.cols);
        }

        T { x: 18; height: 52; text: "Wallpaper"; font.pixelSize: 16; font.weight: Font.Medium }
        T { x: 120; height: 52; text: Shell.screenName; color: Theme.muted; font.pixelSize: 12 }
        T { anchors.right: parent.right; anchors.rightMargin: 18; height: 52; font.pixelSize: 12; color: Theme.muted
            text: win.files.length ? (win.sel + 1) + " of " + win.files.length : "No images in ~/Pictures/Wallpapers" }

        // every image, 3 across; 2 rows show at once, the wheel scrolls (one row per notch)
        GridView {
            id: grid
            x: 8; y: 44
            width: win.cols * (win.tw + 16); height: win.rows * (win.th + 16)
            cellWidth: win.tw + 16; cellHeight: win.th + 16
            model: win.files
            currentIndex: win.sel
            interactive: false
            clip: true
            onCurrentIndexChanged: if (!wheel.scrolling) positionViewAtIndex(currentIndex, GridView.Contain)
            onCountChanged: positionViewAtIndex(currentIndex, GridView.Contain)
            WheelScroll { id: wheel; view: grid; step: grid.cellHeight }
            delegate: Item {
                id: t
                required property string modelData
                required property int index
                readonly property bool on: t.index === win.sel
                width: grid.cellWidth; height: grid.cellHeight
                Item {
                    x: 8; y: 8; width: win.tw; height: win.th
                    scale: t.on ? 1.03 : m.containsMouse ? 1.015 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.med; easing.type: Easing.OutBack } }
                    Rectangle {
                        anchors.fill: parent; anchors.margins: -4; radius: Theme.radiusSm
                        color: "transparent"; border.width: 2.5; border.color: Theme.accent
                        opacity: t.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                    }
                    Rectangle { anchors.fill: parent; radius: Theme.radiusSm; color: Theme.raised }
                    RoundImage { anchors.fill: parent; source: "file://" + t.modelData + (t.modelData.endsWith(".asciiwall") ? "/preview.png" : ""); sourceSize: Qt.size(win.tw * 2, win.th * 2) }
                    // ASCII wallpapers are marked
                    Rectangle {
                        visible: t.modelData.endsWith(".asciiwall")
                        x: 8; y: 8; width: tag.width + 14; height: 22; color: Theme.surface; border.width: 1; border.color: Theme.line
                        T { id: tag; anchors.centerIn: parent; text: "ASCII"; font.pixelSize: 11; color: Theme.fg }
                    }
                    // a click picks it (the colours below update), a double click sets it
                    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: win.sel = t.index; onDoubleClicked: { win.sel = t.index; win.set(); } }
                }
            }
        }
        // a thin scroll indicator on the right while there's more than fits
        Rectangle {
            visible: grid.contentHeight > grid.height
            x: parent.width - 6; y: grid.y + 8 + (grid.height - 16 - height) * (grid.contentY - grid.originY) / Math.max(1, grid.contentHeight - grid.height)
            width: 3; radius: 0; color: Theme.line
            height: Math.max(24, (grid.height - 16) * grid.height / Math.max(1, grid.contentHeight))
        }

        Item {
            y: 44 + win.rows * (win.th + 16) + 4
            width: parent.width; height: 110
            Rule { x: 16; width: parent.width - 32 }
            T { x: 18; y: 10; height: 24; text: "Colours it makes"; font.pixelSize: 12; font.weight: Font.Medium }
            T { anchors.right: parent.right; anchors.rightMargin: 18; y: 10; height: 24; font.pixelSize: 12; color: Theme.muted
                text: "Double-click or Enter to set · scroll or arrows to browse" }
            Row {
                x: 16; y: 40; spacing: 8
                Repeater {
                    model: [["bg", "Background"], ["fg", "Text"], ["muted", "Muted"], ["accent", "Accent"], ["onAccent", "On accent"]]
                    Item {
                        id: sw
                        required property var modelData
                        width: (win.width - 32 - 4 * 8) / 5; height: 60
                        Rectangle { width: parent.width; height: 36; radius: Theme.radiusSm; border.width: 1; border.color: Theme.line
                            color: win.palette ? win.palette[sw.modelData[0]] : Theme.bg
                            Behavior on color { ColorAnimation { duration: Theme.med } } }
                        T { y: 40; height: 16; text: sw.modelData[1]; font.pixelSize: 11; color: Theme.muted }
                    }
                }
            }
        }
    }
}
