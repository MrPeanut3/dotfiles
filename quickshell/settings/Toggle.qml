import QtQuick
import qs

// An on/off switch. With a `key` it keeps its own value (Prefs); without one, set `on` and listen to `toggled`.
Rectangle {
    id: t
    property string key: ""
    property bool start: false
    property bool on: key ? !!Prefs.get(key, start) : false
    signal toggled()
    width: 44; height: 24
    color: on ? Theme.accent : Theme.hover
    border.width: 1; border.color: on ? Theme.accent : Theme.line
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Rectangle {
        y: 4; width: 16; height: 16; x: t.on ? parent.width - width - 4 : 4
        color: t.on ? Theme.accentFg : Theme.fg
        Behavior on x { NumberAnimation { duration: Theme.med; easing.type: Easing.OutBack } }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (t.key) Prefs.set(t.key, !t.on); t.toggled(); } }
}
