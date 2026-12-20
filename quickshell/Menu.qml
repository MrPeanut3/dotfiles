import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// The one menu under the bar's right end. Which bar cell was clicked decides what's in it
// (Shell.open), so two menus can never be open or overlap. Switching cells cross-fades the contents
// and the panel glides to its new height.
PanelWindow {
    id: win
    screen: Shell.targetScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hc-menu"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins.top: Theme.top
    margins.right: Theme.gap
    implicitWidth: Shell.open === "tray" ? 300 : 400
    // the window is as tall as the panel will get, so the panel can grow without the surface resizing each frame
    implicitHeight: Math.max(1, body.height + panel.edge, panel.height)
    color: "transparent"

    HyprlandFocusGrab { active: true; windows: Shell.grabWindows(win); onCleared: Shell.close() }

    // the most a list inside may grow before it scrolls
    readonly property int room: screen ? screen.height - Theme.top - Theme.gap : 1000

    Panel {
        id: panel
        width: win.width
        height: body.height + panel.edge
        Behavior on height { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        clip: true
        focus: true
        Keys.onEscapePressed: Shell.close()
        Keys.onLeftPressed: if (body.item && Shell.open === "clock") body.item.step(-1)
        Keys.onRightPressed: if (body.item && Shell.open === "clock") body.item.step(1)

        Loader {
            id: body
            width: parent.width
            readonly property string what: Shell.open
            sourceComponent: what === "clock" ? clock : what === "system" ? system
                : what === "volume" ? volume : what === "brightness" ? brightness : what === "tray" ? tray : notifications
            onLoaded: { item.opacity = 0; fadeIn.target = item; fadeIn.restart(); }
            NumberAnimation { id: fadeIn; property: "opacity"; from: 0; to: 1; duration: Theme.med; easing.type: Easing.OutCubic }
        }
    }

    Component {
        id: clock
        Column {
            width: body.width
            spacing: 6
            function step(d) { calendar.step(d); }
            CalendarView { id: calendar; width: parent.width }
            Rule { width: parent.width - 16; x: 8 }
            NotifList { width: parent.width; maxHeight: Math.max(72, Math.min(360, win.room - calendar.height - 60)) }
        }
    }
    Component { id: notifications; NotifList { width: body.width; maxHeight: Math.min(680, win.room - 60) } }
    Component {
        id: system
        Column {
            width: body.width
            spacing: 6
            SystemList { width: parent.width }
            SwitchRow { width: parent.width }
        }
    }
    Component { id: tray; TrayMenu { width: body.width; maxHeight: win.room - 120 } }
    Component { id: volume; VolumeMenu { width: body.width } }
    Component { id: brightness; BrightnessMenu { width: body.width } }
}
