import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// Super+W: quick access. Only the wallpapers marked in Wallpaper Studio, with search, tag and colour filters. A double click or Enter sets
// one on this monitor. Nothing is edited here.
PanelWindow {
    id: win
    screen: Shell.targetScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hc-wallpaper-picker"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true }
    margins.top: Theme.top
    implicitWidth: 944
    implicitHeight: 620
    color: "transparent"

    HyprlandFocusGrab { active: true; windows: Shell.grabWindows(win); onCleared: Shell.close() }
    Component.onCompleted: { Library.reload(); browser.focusSearch(); }
    readonly property bool none: Library.loaded && !Library.items.some(i => i.quick)

    Panel {
        anchors.fill: parent
        inset: 0
        T { x: 18; height: 52; text: "Quick access"; font.pixelSize: 16; font.weight: Font.Medium }
        T { x: 140; height: 52; text: Shell.screenName; color: Theme.muted; font.pixelSize: 12 }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 12; y: 11; spacing: 6
            Btn { text: "Old picker"; onClicked: Shell.show("picker", Shell.screenName) }
            Btn { text: "Open Studio"; on: true; onClicked: Shell.openStudio(Shell.screenName) }
        }
        WallBrowser {
            id: browser
            x: 8; y: 52; width: parent.width - 16; height: parent.height - 60
            quickOnly: true
            current: Wallpapers.of(Shell.screenName)
            onActivated: path => { Wallpapers.set(Shell.screenName, path); Shell.close(); }
            onDismissed: Shell.close()
        }
        T { visible: win.none || Library.error !== ""; anchors.centerIn: parent; width: 480; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; color: Theme.muted
            text: Library.error || "Nothing here yet. Open Studio and press “+ Quick” on the wallpapers you want." }
        T { visible: !win.none && Library.loaded && browser.shown.length === 0; anchors.centerIn: parent; color: Theme.muted; text: "No wallpaper matches" }
    }
}
