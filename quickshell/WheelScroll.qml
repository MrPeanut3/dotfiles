import QtQuick

// Mouse-wheel scrolling for a non-interactive ListView/GridView/Flickable (`view`): `step` px per wheel
// notch (a touchpad in proportion), gliding to a stop and never past either end.
WheelHandler {
    id: w
    property Flickable view
    property real step: 44
    property real goal: 0
    readonly property bool scrolling: anim.running
    target: null
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: e => {
        if (!view) return;
        const top = view.originY;
        const bottom = top + Math.max(0, view.contentHeight - view.height);
        const from = anim.running ? goal : view.contentY;
        // angleDelta, not pixelDelta: on Wayland a plain mouse wheel also reports a tiny pixelDelta (15 px a notch)
        const d = -e.angleDelta.y / 120 * step;
        goal = Math.max(top, Math.min(bottom, from + d));
        anim.to = goal;
        anim.restart();
    }
    property NumberAnimation anim: NumberAnimation {
        target: w.view; property: "contentY"; duration: Theme.med; easing.type: Easing.OutCubic
    }
}
