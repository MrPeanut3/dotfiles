import QtQuick
import Quickshell.Services.Pipewire

// Sound: this PC's output and input (volume, device) and every app playing sound, each with its own
// volume and mute.
MusicPage {
    id: page
    property var app
    spacing: 24
    readonly property var apps: Pipewire.nodes.values.filter(n => n.isStream && n.audio && !n.isSink
        && !String(n.name).startsWith("hc_music_eq") && (n.properties["media.class"] || "") === "Stream/Output/Audio")
    PwObjectTracker { objects: page.apps }

    Column {
        x: 10; spacing: 4
        T { text: "Sound"; font.pixelSize: 30; font.weight: Font.Bold }
        T { text: "Where this PC's sound goes, and how loud each app is"; font.pixelSize: 13; color: Theme.muted }
    }
    Row {
        width: parent.width; spacing: 24
        Rectangle {
            width: (parent.width - 24) / 2; height: devs.implicitHeight + 16; color: Theme.raised
            VolumeMenu { id: devs; x: 8; y: 8; width: parent.width - 16 }
        }
        Column {
            width: (parent.width - 24) / 2; spacing: 4
            T { x: 10; height: 28; text: "Apps"; font.pixelSize: 14; font.weight: Font.Medium }
            T { visible: page.apps.length === 0; x: 10; height: 30; text: "No app is playing sound"; color: Theme.muted; font.pixelSize: 12 }
            Repeater {
                model: page.apps
                Item {
                    id: a
                    required property var modelData
                    readonly property string label: modelData.properties["application.name"] || modelData.description || modelData.name
                    readonly property string what: modelData.properties["media.name"] || ""
                    readonly property int value: Math.round((modelData.audio ? modelData.audio.volume : 0) * 100)
                    readonly property bool muted: modelData.audio ? modelData.audio.muted : false
                    readonly property bool inEq: Music.eq.on && (Music.eq.scope === "all" || /librespot|spotify/i.test(label + " " + (modelData.properties["application.process.binary"] || "")))
                    width: parent.width; height: 70
                    Rectangle { anchors.fill: parent; color: Theme.raised }
                    T { x: 12; y: 8; width: parent.width - 120; height: 20; elide: Text.ElideRight; text: a.label; font.pixelSize: 14; font.weight: Font.Medium }
                    T { x: 12; y: 26; width: parent.width - 120; height: 16; elide: Text.ElideRight; text: a.what; font.pixelSize: 11; color: Theme.muted; visible: a.what !== a.label }
                    Rectangle { visible: a.inEq; anchors.right: parent.right; anchors.rightMargin: 60; y: 10; width: et.implicitWidth + 10; height: 18; color: Theme.accentSoft
                        T { id: et; anchors.centerIn: parent; text: "EQ"; font.pixelSize: 10; font.weight: Font.Medium; color: Theme.accent } }
                    T { anchors.right: parent.right; anchors.rightMargin: 12; y: 8; height: 20; text: a.muted ? "Muted" : a.value + "%"; font.pixelSize: 13; color: a.muted ? Theme.muted : Theme.fg }
                    IconHit { x: 6; y: 40; box: 26; size: 15; icon: a.muted || a.value === 0 ? "speaker-x" : "speaker-high"; on: a.muted; dot: false
                        onClicked: if (a.modelData.audio) a.modelData.audio.muted = !a.muted }
                    Item {
                        id: tr
                        x: 40; y: 42; width: parent.width - 54; height: 22
                        Meter { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; value: a.muted ? 0 : Math.min(100, a.value); fill: a.muted ? Theme.muted : Theme.accent }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor; preventStealing: true
                            function set(x) { if (a.modelData.audio) { a.modelData.audio.muted = false; a.modelData.audio.volume = Math.max(0, Math.min(1, x / tr.width)); } }
                            onPressed: m => set(m.x)
                            onPositionChanged: m => { if (pressed) set(m.x); }
                            onWheel: w => { if (a.modelData.audio) a.modelData.audio.volume = Math.max(0, Math.min(1, a.modelData.audio.volume + (w.angleDelta.y > 0 ? 0.05 : -0.05))); }
                        }
                    }
                }
            }
        }
    }
}
