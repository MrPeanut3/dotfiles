pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Default speaker and microphone from PipeWire.
Singleton {
    id: root
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool ready: !!(sink && sink.audio)
    readonly property int percent: ready ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: ready ? sink.audio.muted : false
    readonly property int micPercent: source && source.audio ? Math.round(source.audio.volume * 100) : 0
    readonly property bool micMuted: source && source.audio ? source.audio.muted : false
    readonly property string sinkName: sink ? (sink.description || sink.nickname || sink.name || "") : ""
    readonly property string sourceName: source ? (source.description || source.nickname || source.name || "") : ""

    // bumps every time the volume or mute changes, so the OSD can show
    property int changes: 0
    property bool settled: false
    onPercentChanged: if (settled) changes++
    onMutedChanged: if (settled) changes++
    Timer { interval: 2000; running: true; onTriggered: root.settled = true }

    function setVolume(p) { if (ready) { sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(1, p / 100)); } }
    function nudge(d) { setVolume(percent + d); }
    function toggleMute() { if (ready) sink.audio.muted = !sink.audio.muted; }
    function setMic(p) { if (source && source.audio) source.audio.volume = Math.max(0, Math.min(1, p / 100)); }

    function toggleMicMute() { if (source && source.audio) source.audio.muted = !source.audio.muted; }

    PwObjectTracker { objects: [root.sink, root.source] }
}
