import QtQuick

// Volume OSD in the middle of the bar for 1.5 s after a change: [speaker icon] [track] 45%.
// Fades and grows in, the track glides to the new level.
Row {
    id: o
    property bool active: true
    property bool shown: false
    spacing: 10
    height: Theme.bar
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.9
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Theme.med; easing.type: Easing.OutBack } }

    Connections {
        target: Audio
        function onChangesChanged() { if (o.active && Audio.ready) { o.shown = true; hide.restart(); } }
    }
    Timer { id: hide; interval: 1500; onTriggered: o.shown = false }

    Icon { name: Audio.muted ? "speaker-x" : "speaker-high"; anchors.verticalCenter: parent.verticalCenter }
    Meter { anchors.verticalCenter: parent.verticalCenter; width: 200; height: 6; value: Audio.muted ? 0 : Audio.percent }
    T { text: Audio.percent + "%"; font.weight: Font.Medium; height: parent.height; width: 36 }
}
