import QtQuick

// A 0-100 slider with a knob (volume, brightness): drag, click or scroll. `moved` gives the new value;
// `dim` greys it out and shows it empty (muted). The knob glides unless it's being dragged.
Item {
    id: lv
    property int value: 0
    property bool dim: false
    signal moved(int v)
    height: 30
    readonly property int shown: dim ? 0 : value

    Meter { id: track; anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 8; value: lv.shown
        fill: lv.dim ? Theme.muted : Theme.accent }
    // the knob
    Rectangle {
        width: 12; height: 16; radius: 0
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(parent.width - width, parent.width * Math.min(1, lv.shown / 100) - width / 2))
        Behavior on x { enabled: !drag.pressed; NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        color: Theme.fg
        border.width: 3; border.color: lv.dim ? Theme.muted : Theme.accent
        scale: drag.pressed ? 1.25 : drag.containsMouse ? 1.1 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function set(mx) { lv.moved(Math.round(Math.max(0, Math.min(1, mx / track.width)) * 100)); }
        onPressed: m => set(m.x)
        onPositionChanged: m => { if (pressed) set(m.x); }
        onWheel: w => lv.moved(Math.max(0, Math.min(100, lv.value + (w.angleDelta.y > 0 ? 5 : -5))))
    }
}
