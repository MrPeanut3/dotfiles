import QtQuick

// A horizontal bar: square track, filled to `value` percent; the fill glides to new values.
Rectangle {
    id: m
    property real value: 0
    property color fill: Theme.accent
    height: 8
    radius: 0
    color: Theme.raised
    Rectangle {
        height: parent.height; radius: parent.radius
        width: Math.max(value > 0 ? height : 0, parent.width * Math.max(0, Math.min(1, m.value / 100)))
        color: m.fill
        Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
}
