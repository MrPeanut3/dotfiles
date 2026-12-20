import QtQuick
import qs

// A slider with its value written next to it. `key` as in Toggle.
Row {
    id: a
    property string key
    property real start: 0
    property real from: 0
    property real to: 1
    property real step: 0.01
    property var say: v => String(v)
    readonly property real value: Number(Prefs.get(key, start))
    spacing: 12
    Slider { width: 200; from: a.from; to: a.to; step: a.step; value: a.value; wheel: false; onMoved: v => Prefs.set(a.key, v) }
    T { width: 58; height: 24; horizontalAlignment: Text.AlignRight; text: a.say(a.value); font.pixelSize: 12; color: Theme.muted }
}
