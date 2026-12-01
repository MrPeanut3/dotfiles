import QtQuick
import Quickshell
import Quickshell.Wayland

// The screenshot overlay: the frozen screen under the bar, dimmed outside the selection, with a rounded
// accent outline, round corner handles and a size label. REGION: drag. WINDOW: click a window. SCREEN: click anywhere.
// Enter takes it, Tab switches mode, Esc cancels. With Shot.video the pick starts a recording.
PanelWindow {
    id: win
    screen: Shell.targetScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hc-screenshot"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    margins.top: Theme.barZone
    color: Theme.bg

    // selection in this window's coordinates (the screen is Theme.barZone higher)
    property real sx: 0
    property real sy: 0
    property real sw: 0
    property real sh: 0
    property bool picking: false
    readonly property var mon: Windows.monitors.find(m => m.name === Shell.screenName) || Windows.focusedMon
    readonly property var hoverWin: {
        if (Shot.mode !== "WINDOW") return null;
        for (const w of Windows.items) {
            const x = w.x - mon.x, y = w.y - mon.y - Theme.barZone;
            if (mouse.mouseX >= x && mouse.mouseX < x + w.w && mouse.mouseY >= y && mouse.mouseY < y + w.h) return w;
        }
        return null;
    }
    Component.onCompleted: Windows.refresh()

    function selection() {
        if (Shot.mode === "SCREEN") return [0, 0, win.width, win.height + Theme.barZone];
        if (Shot.mode === "WINDOW") return hoverWin ? [hoverWin.x - mon.x, hoverWin.y - mon.y, hoverWin.w, hoverWin.h] : null;
        return sw > 1 && sh > 1 ? [sx, sy + Theme.barZone, sw, sh] : null;
    }
    function take() {
        const s = selection();
        if (s) Shot.take(s[0], s[1], s[2], s[3], Shot.editNext);
        Shot.editNext = false;
    }

    Image { y: -Theme.barZone; source: Shot.frozen ? "file://" + Shot.frozen : ""; cache: false; width: win.width; height: win.height + Theme.barZone }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) Shell.close();
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.take();
            else if (e.key === Qt.Key_Tab) { const m = ["REGION", "WINDOW", "SCREEN"]; Shot.mode = m[(m.indexOf(Shot.mode) + 1) % 3]; }
        }
    }

    // what will be taken
    readonly property var cur: Shot.mode === "WINDOW" && hoverWin ? [hoverWin.x - mon.x, hoverWin.y - mon.y - Theme.barZone, hoverWin.w, hoverWin.h]
                               : Shot.mode === "REGION" && (sw > 1 || picking) ? [sx, sy, sw, sh] : null
    // dim everything but the selection (all of it while nothing is picked)
    Item {
        anchors.fill: parent
        readonly property var c: win.cur || [0, 0, 0, 0]
        readonly property color shade: Qt.rgba(0, 0, 0, 0.45)
        Rectangle { color: parent.shade; x: 0; y: 0; width: win.width; height: parent.c[1] }
        Rectangle { color: parent.shade; x: 0; y: parent.c[1] + parent.c[3]; width: win.width; height: win.height - y }
        Rectangle { color: parent.shade; x: 0; y: parent.c[1]; width: parent.c[0]; height: parent.c[3] }
        Rectangle { color: parent.shade; x: parent.c[0] + parent.c[2]; y: parent.c[1]; width: win.width - x; height: parent.c[3] }
    }
    Item {
        visible: !!win.cur
        readonly property var c: win.cur || [0, 0, 0, 0]
        Rectangle { x: parent.c[0] - 1; y: parent.c[1] - 1; width: parent.c[2] + 2; height: parent.c[3] + 2
            color: "transparent"; border.width: 2; border.color: Theme.accent; radius: 0 }
        Repeater {
            model: 4
            Rectangle { required property int index; color: Theme.fg; border.width: 2; border.color: Theme.accent; width: 12; height: 12; radius: 0
                x: parent.c[0] + (index % 2) * parent.c[2] - 6; y: parent.c[1] + Math.floor(index / 2) * parent.c[3] - 6 }
        }
        Rectangle {
            color: Theme.surface
            border.width: 1; border.color: Theme.line
            width: size.implicitWidth + 20; height: 26; radius: 0
            x: Math.max(0, Math.min(win.width - width, parent.c[0] + parent.c[2] / 2 - width / 2))
            y: parent.c[1] + parent.c[3] + 34 > win.height ? parent.c[1] + parent.c[3] - 34 : parent.c[1] + parent.c[3] + 8
            T { id: size; anchors.centerIn: parent; text: Math.round(parent.parent.c[2]) + " × " + Math.round(parent.parent.c[3]) + (Shot.video ? "  ·  Record" : ""); font.pixelSize: 12; font.weight: Font.Medium }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.CrossCursor
        property real ax; property real ay
        onPressed: m => { if (Shot.mode === "REGION") { ax = m.x; ay = m.y; win.sx = m.x; win.sy = m.y; win.sw = 0; win.sh = 0; win.picking = true; } }
        onPositionChanged: m => { if (pressed && Shot.mode === "REGION") {
            win.sx = Math.min(ax, m.x); win.sy = Math.min(ay, m.y); win.sw = Math.abs(m.x - ax); win.sh = Math.abs(m.y - ay); } }
        onReleased: { win.picking = false; if (Shot.mode === "REGION" && win.sw > 2) win.take(); }
        onClicked: { if (Shot.mode !== "REGION") win.take(); }
    }
}
