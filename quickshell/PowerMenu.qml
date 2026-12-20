import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// The power menu: floats under the power button at the bar's left end.
// Lock, Sleep, Log out, Restart, Shut down. The last three ask again on the first click (or Enter):
// the row turns accent and says "Click again to …". One highlight glides to the row under the mouse.
// Up/Down pick a row, Enter runs it, Escape closes.
PanelWindow {
    id: win
    screen: Shell.targetScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hc-power"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    margins.top: Theme.top
    margins.left: Theme.gap
    implicitWidth: 240
    implicitHeight: panel.height
    color: "transparent"

    // name, command, icon, what the confirm line says
    readonly property var actions: [["Lock", "lock", "lock", ""], ["Sleep", "systemctl suspend", "moon", ""]].concat(Stealth.ready ? [["Stealth mode", "stealth", "moon-stars", ""]] : [], [
        ["Log out", "exit", "sign-out", "log out"],
        ["Restart", "systemctl reboot", "arrow-clockwise", "restart"],
        ["Shut down", "systemctl poweroff", "power", "shut down"]])
    readonly property int row: 42
    property string confirm: ""     // action waiting for a second click
    property int sel: -1            // row picked with the keyboard
    property int hov: -1            // row under the mouse
    readonly property int hot: hov >= 0 ? hov : sel

    HyprlandFocusGrab { active: true; windows: Shell.grabWindows(win); onCleared: Shell.close() }

    function run(i) {
        const [name, cmd, , ask] = actions[i];
        if (ask && confirm !== name) { confirm = name; confirmTimer.restart(); return; }
        Shell.close();
        if (cmd === "lock") Lock.lock();
        else if (cmd === "stealth") Stealth.start();
        else if (cmd === "exit") Windows.dispatch("hl.dsp.exit()");
        else Quickshell.execDetached(["sh", "-c", cmd]);
    }

    Panel {
        id: panel
        width: win.width
        height: list.height + edge
        focus: true
        Keys.onEscapePressed: Shell.close()
        Keys.onUpPressed: { win.sel = (win.sel <= 0 ? win.actions.length : win.sel) - 1; win.confirm = ""; }
        Keys.onDownPressed: { win.sel = (win.sel + 1) % win.actions.length; win.confirm = ""; }
        Keys.onReturnPressed: if (win.sel >= 0) win.run(win.sel)
        Keys.onEnterPressed: if (win.sel >= 0) win.run(win.sel)

        // the gliding highlight
        Rectangle {
            visible: win.hot >= 0
            width: parent.width; height: win.row
            y: Math.max(0, win.hot) * win.row
            radius: Theme.radiusSm
            color: Theme.hover
            Behavior on y { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        }
        Column {
            id: list
            width: parent.width
            Repeater {
                model: win.actions
                Item {
                    id: p
                    required property var modelData
                    required property int index
                    readonly property bool asking: win.confirm === modelData[0]
                    width: list.width; height: win.row
                    Pill { anchors.fill: parent; on: p.asking }
                    Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: p.modelData[2]; size: 18
                        color: p.asking ? Theme.accentFg : Theme.fg }
                    T {
                        x: 42; height: parent.height
                        text: p.asking ? "Click again to " + p.modelData[3] : p.modelData[0]
                        font.weight: p.asking ? Font.Medium : Font.Normal
                        color: p.asking ? Theme.accentFg : Theme.fg
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: win.hov = p.index
                        onExited: if (win.hov === p.index) win.hov = -1
                        onClicked: win.run(p.index)
                    }
                }
            }
        }
    }
    Timer { id: confirmTimer; interval: 3000; onTriggered: win.confirm = "" }
}
