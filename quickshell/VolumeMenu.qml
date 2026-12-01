import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire

// Output and input: a slider each (the icon button mutes), and the devices to switch between.
Column {
    id: root
    spacing: 4
    // devices with nothing plugged in (every port "not available") are left out: they can't be picked
    property var unplugged: []
    readonly property var devices: Pipewire.nodes.values.filter(n => n.audio && !n.isStream && unplugged.indexOf(n.name) < 0)
        .sort((a, b) => a.name.localeCompare(b.name))

    Process {
        running: true
        command: ["sh", "-c", "pactl -f json list sinks; echo; echo '\x1e'; pactl -f json list sources"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.unplugged = [].concat(...text.split("\x1e").map(part => JSON.parse(part)))
                        .filter(d => d.ports.length && d.ports.every(p => p.availability === "not available")).map(d => d.name);
                } catch (e) { console.warn("audio ports:", e); }
            }
        }
    }

    Section {
        title: "Output"; icon: Audio.muted ? "speaker-x" : "speaker-high"; value: Audio.percent; muted: Audio.muted; current: Audio.sink
        model: root.devices.filter(n => n.isSink)
        onMoved: v => Audio.setVolume(v)
        onToggled: Audio.toggleMute()
        onPicked: node => Pipewire.preferredDefaultAudioSink = node
    }
    Rule { width: root.width - 20; x: 10 }
    Section {
        title: "Input"; icon: Audio.micMuted ? "microphone-slash" : "microphone"; value: Audio.micPercent; muted: Audio.micMuted; current: Audio.source
        model: root.devices.filter(n => !n.isSink)
        onMoved: v => Audio.setMic(v)
        onToggled: Audio.toggleMicMute()
        onPicked: node => Pipewire.preferredDefaultAudioSource = node
    }

    // A volume slider (drag, click or scroll; the icon mutes) and the devices to pick from.
    component Section: Column {
        id: sec
        property string title
        property string icon
        property int value
        property bool muted
        property var current
        property var model: []
        signal moved(int v)
        signal toggled()
        signal picked(var node)
        width: root.width
        spacing: 2

        Item {
            width: parent.width; height: 70
            T { x: 10; y: 8; height: 20; text: sec.title; font.pixelSize: 14; font.weight: Font.Medium }
            T { anchors.right: parent.right; anchors.rightMargin: 10; y: 8; height: 20; text: sec.muted ? "Muted" : sec.value + "%"
                font.weight: Font.Medium; color: sec.muted ? Theme.muted : Theme.fg }
            Btn { x: 2; y: 34; icon: sec.icon; on: sec.muted; onClicked: sec.toggled() }
            Item {
                id: slider
                x: 44; y: 34; width: parent.width - x - 12; height: 30
                Meter { id: track; anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 8; value: sec.muted ? 0 : sec.value
                    fill: sec.muted ? Theme.muted : Theme.accent }
                // the knob
                Rectangle {
                    width: 12; height: 16; radius: 0
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(parent.width - width, parent.width * Math.min(1, (sec.muted ? 0 : sec.value) / 100) - width / 2))
                    Behavior on x { enabled: !drag.pressed; NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                    color: Theme.fg
                    border.width: 3; border.color: sec.muted ? Theme.muted : Theme.accent
                    scale: drag.pressed ? 1.25 : drag.containsMouse ? 1.1 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
                }
                MouseArea {
                    id: drag
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    function set(mx) { sec.moved(Math.round(Math.max(0, Math.min(1, mx / track.width)) * 100)); }
                    onPressed: m => set(m.x)
                    onPositionChanged: m => { if (pressed) set(m.x); }
                    onWheel: w => sec.moved(Math.max(0, Math.min(100, sec.value + (w.angleDelta.y > 0 ? 5 : -5))))
                }
            }
        }
        T { visible: sec.model.length === 0; x: 10; height: 30; text: "No device"; color: Theme.muted; font.pixelSize: 12 }
        Repeater {
            model: sec.model
            Item {
                id: dev
                required property var modelData
                readonly property bool on: !!sec.current && sec.current.id === modelData.id
                width: sec.width; height: 34
                Pill { anchors.fill: parent; hot: mouse.containsMouse }
                // a radio dot: the device in use
                Rectangle {
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    width: 14; height: 14; radius: 7; color: "transparent"
                    border.width: 1.5; border.color: dev.on ? Theme.accent : Theme.muted
                    Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: Theme.accent
                        scale: dev.on ? 1 : 0; Behavior on scale { NumberAnimation { duration: Theme.med; easing.type: Easing.OutBack } } }
                }
                T { x: 36; height: 34; width: parent.width - x - 10; elide: Text.ElideRight; font.pixelSize: 12
                    text: dev.modelData.description || dev.modelData.nickname || dev.modelData.name
                    color: dev.on ? Theme.fg : Qt.tint(Theme.fg, Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.4)) }
                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sec.picked(dev.modelData) }
            }
        }
    }
}
