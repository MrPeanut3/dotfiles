import QtQuick

// A square slider: click or drag anywhere on it; the wheel steps. `moved` gives the new value.
Item {
    id: s
    property real from: 0
    property real to: 1
    property real step: 0.01
    property real value: 0
    property bool wheel: true      // off on a page that scrolls: the wheel then belongs to the page
    signal moved(real v)
    implicitHeight: 24
    readonly property real share: Math.max(0, Math.min(1, (value - from) / (to - from)))
    function take(v) { moved(Math.max(from, Math.min(to, Math.round(v / step) * step))); }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 8; color: Theme.raised
        Rectangle { height: 8; width: parent.width * s.share; color: Theme.accent }
    }
    Rectangle { x: s.share * (s.width - width); anchors.verticalCenter: parent.verticalCenter; width: 10; height: 18; color: Theme.fg }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: e => s.take(s.from + (e.x - 5) / (width - 10) * (s.to - s.from))
        onPositionChanged: e => { if (pressed) s.take(s.from + (e.x - 5) / (width - 10) * (s.to - s.from)); }
        onWheel: e => { if (!s.wheel) e.accepted = false; else s.take(s.value + (e.angleDelta.y > 0 ? s.step : -s.step) * 2); }
    }
}
