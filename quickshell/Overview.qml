import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// This monitor's endless desktop from far away. One grid cell = one screen; the accent box is where you are.
// The other monitor shows as a box, with the windows on its screen right now (its desktop is its own).
// Click a window: go there. Drag a window: move it (into the other monitor's box: onto that desktop).
// Drag the background: move the view. Scroll: zoom. Esc closes.
PanelWindow {
    id: win
    screen: Shell.targetScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hc-overview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    margins.top: Theme.barZone
    color: Theme.surface

    property real scale: 1 / 8
    Behavior on scale { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
    readonly property var here: Windows.focusedMon
    // the middle of the overview shows the middle of the focused screen
    property real panX: 0
    property real panY: 0
    readonly property real ox: width / 2 - (here.x + here.width / 2) * scale + panX
    readonly property real oy: height / 2 - (here.y + here.height / 2) * scale + panY
    function sx(x) { return ox + x * scale; }
    function sy(y) { return oy + y * scale; }
    // everything on this desktop; from the other one only what its screen shows
    function shown(w) {
        if (w.workspace === here.workspace) return true;
        const m = Windows.monitors.find(m => m.workspace === w.workspace);
        const cx = w.x + w.w / 2, cy = w.y + w.h / 2;
        return !!m && cx >= m.x && cx < m.x + m.width && cy >= m.y && cy < m.y + m.height;
    }

    // The boxes drawn. Frozen while one is dragged: a refresh (a terminal retitling itself is enough) would
    // rebuild them and drop the drag.
    property bool held: false
    property var list: []
    function update() { if (!held) list = Windows.items.filter(w => shown(w)); }
    Connections { target: Windows; function onItemsChanged() { win.update(); } }
    Component.onCompleted: { update(); Windows.refresh(); }

    // Window `w` was dragged by (dx, dy) and let go with the pointer at (px, py). As with a real drag, the pointer
    // decides the desktop. hypr-canvas moves it, and pushes it clear if it landed on another window.
    function drop(w, dx, dy, px, py) {
        let x = w.x + dx / scale, y = w.y + dy / scale;
        const lx = (px - ox) / scale, ly = (py - oy) / scale;
        const other = Windows.monitors.find(m => m.name !== here.name
            && lx >= m.x && lx < m.x + m.width && ly >= m.y && ly < m.y + m.height);
        if (other) { // keep it on that screen, or it would vanish from view
            const keep = (v, lo, room) => room < 0 ? lo + room / 2 : Math.max(lo, Math.min(lo + room, v));
            x = keep(x, other.x, other.width - w.w);
            y = keep(y, other.y, other.height - w.h);
        }
        Desk.run(["place", w.address, String(Math.round(x)), String(Math.round(y)), String(other ? other.workspace : here.workspace)]);
        settle.restart();
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Shell.close()
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Tab) { Shell.close(); e.accepted = true; }
            else if (e.key === Qt.Key_Plus || e.key === Qt.Key_Equal) win.scale = Math.min(1 / 3, win.scale * 1.25);
            else if (e.key === Qt.Key_Minus) win.scale = Math.max(1 / 40, win.scale / 1.25);
        }
    }

    // grid: lines every screen width/height, lined up with the focused screen
    Canvas {
        id: grid
        anchors.fill: parent
        property real cw: win.here.width * win.scale
        property real ch: win.here.height * win.scale
        property real gx: win.sx(win.here.x)
        property real gy: win.sy(win.here.y)
        onCwChanged: requestPaint(); onChChanged: requestPaint(); onGxChanged: requestPaint(); onGyChanged: requestPaint()
        onPaint: {
            const g = getContext("2d");
            g.reset();
            g.fillStyle = Theme.line;
            let x0 = gx % cw; if (x0 < 0) x0 += cw;
            let y0 = gy % ch; if (y0 < 0) y0 += ch;
            for (let x = x0; x < width; x += cw) g.fillRect(Math.round(x), 0, Theme.rule, height);
            for (let y = y0; y < height; y += ch) g.fillRect(0, Math.round(y), width, Theme.rule);
        }
    }

    // drag to move the view; the real desktop follows when you let go
    MouseArea {
        id: drag
        anchors.fill: parent
        property real px; property real py; property real sx0; property real sy0
        onPressed: m => { px = m.x; py = m.y; sx0 = win.panX; sy0 = win.panY; }
        onPositionChanged: m => { if (pressed) { win.panX = sx0 + m.x - px; win.panY = sy0 + m.y - py; } }
        onReleased: m => {
            const dx = -(m.x - px) / win.scale, dy = -(m.y - py) / win.scale;
            if (Math.abs(m.x - px) + Math.abs(m.y - py) < 4) return;
            Desk.panBy(dx, dy);
            win.panX = 0; win.panY = 0;
            settle.restart();
        }
        onWheel: w => win.scale = w.angleDelta.y > 0 ? Math.min(1 / 3, win.scale * 1.25) : Math.max(1 / 40, win.scale / 1.25)
    }
    Timer { id: settle; interval: 150; onTriggered: { win.held = false; Windows.refresh(); } }

    // other monitors, then windows, then where you are
    Repeater {
        model: Windows.monitors.filter(m => m.name !== win.here.name)
        Rectangle { required property var modelData; x: win.sx(modelData.x); y: win.sy(modelData.y)
            width: modelData.width * win.scale; height: modelData.height * win.scale; radius: 0
            color: "transparent"; border.width: 2; border.color: Theme.muted; opacity: 0.6 }
    }
    Repeater {
        model: win.list
        Item {
            id: w
            required property var modelData
            property real dx: 0   // how far it has been dragged
            property real dy: 0
            property bool moved: false
            x: win.sx(modelData.x) + dx; y: win.sy(modelData.y) + dy
            z: moved ? 1 : 0
            width: Math.max(8, modelData.w * win.scale); height: Math.max(8, modelData.h * win.scale)
            scale: hover.containsMouse ? 1.04 : 1
            Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
            Rectangle { anchors.fill: parent; radius: 0; color: Theme.bg
                border.width: hover.containsMouse ? 2 : 1; border.color: hover.containsMouse ? Theme.accent : Theme.line
                Behavior on border.color { ColorAnimation { duration: Theme.fast } } }
            T { x: 7; y: 4; height: 14; width: parent.width - 12; elide: Text.ElideRight; text: w.modelData.cls; font.pixelSize: 10; font.weight: Font.Medium
                visible: parent.width > 30 && parent.height > 18 }
            MouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: w.moved ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                property point from   // where it was pressed, in the overview (this area moves with the box)
                onPressed: m => { from = mapToItem(null, m.x, m.y); w.moved = false; }
                onPositionChanged: m => {
                    if (!pressed) return;
                    const p = mapToItem(null, m.x, m.y);
                    if (!w.moved && Math.abs(p.x - from.x) + Math.abs(p.y - from.y) < 4) return;
                    w.moved = true; win.held = true;
                    w.dx = p.x - from.x; w.dy = p.y - from.y;
                }
                onReleased: m => {
                    if (!w.moved) return;
                    const p = mapToItem(null, m.x, m.y);
                    win.drop(w.modelData, w.dx, w.dy, p.x, p.y);
                }
                onCanceled: { w.dx = 0; w.dy = 0; w.moved = false; win.held = false; }
                onClicked: { if (!w.moved) { Shell.close(); Windows.focus(w.modelData.address); } }
            }
        }
    }
    Rectangle { x: win.sx(win.here.x) - 3; y: win.sy(win.here.y) - 3; width: win.here.width * win.scale + 6; height: win.here.height * win.scale + 6
        radius: 0; color: "transparent"; border.width: 2.5; border.color: Theme.accent }

    Rectangle {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 20 }
        width: hints.implicitWidth + 32; height: 38; radius: 0
        color: Theme.surface; border.width: 1; border.color: Theme.line
        T { id: hints; anchors.centerIn: parent; font.pixelSize: 12; color: Theme.muted
            text: "Click a window to go there  ·  Drag it to move it  ·  Drag the background to pan  ·  Scroll to zoom  ·  Esc to close" }
    }
}
