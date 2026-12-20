import QtQuick

// Volume or brightness OSD in the middle of the bar for 1.5 s after a change: [icon] [track] 45%.
// Fades and grows in, the track glides to the new level.
Row {
    id: o
    property bool active: true
    property bool shown: false
    property bool light: false          // showing brightness, not volume
    readonly property int level: light ? Brightness.percentOn(screenName) : Audio.percent
    property string screenName: ""
    spacing: 10
    height: Theme.bar
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.9
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Theme.med; easing.type: Easing.OutBack } }

    Connections {
        target: Audio
        function onChangesChanged() { if (o.active && Audio.ready) { o.light = false; o.shown = true; hide.restart(); } }
    }
    Connections {
        target: Brightness
        // not while the brightness menu is open: its sliders show it already
        function onChangesChanged() { if (o.active && Shell.open !== "brightness") { o.light = true; o.shown = true; hide.restart(); } }
    }
    Timer { id: hide; interval: 1500; onTriggered: o.shown = false }

    Icon { name: o.light ? (o.level < 50 ? "sun-dim" : "sun") : Audio.muted ? "speaker-x" : "speaker-high"; anchors.verticalCenter: parent.verticalCenter }
    Meter { anchors.verticalCenter: parent.verticalCenter; width: 200; height: 6; value: !o.light && Audio.muted ? 0 : o.level }
    T { text: o.level + "%"; font.weight: Font.Medium; height: parent.height; width: 36 }
}
