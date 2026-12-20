import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire

// Output and input: a slider each (the icon button mutes), and the devices to switch between.
Column {
    id: root
    spacing: 4
    // devices with nothing plugged in (every port "not available") are left out: they can't be picked
    property var unplugged: []
    // (the Music equalizer's own sink isn't a device: its output follows the default, so picking it would feed itself)
    readonly property var devices: Pipewire.nodes.values.filter(n => n.audio && !n.isStream && unplugged.indexOf(n.name) < 0 && !String(n.name).startsWith("hc_music_eq"))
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
            Level { x: 44; y: 34; width: parent.width - x - 12; value: sec.value; dim: sec.muted; onMoved: v => sec.moved(v) }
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
