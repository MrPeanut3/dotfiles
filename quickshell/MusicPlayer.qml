import QtQuick

// The player along the bottom: the song (cover, title, artists, like) on the left, the controls and the
// seek bar in the middle, the side panels, equalizer, device and volume on the right.
Panel {
    id: bar
    property var app
    inset: 0
    readonly property var now: Music.track

    // ---- the song ----
    Item {
        id: song
        x: 12; width: Math.min(340, parent.width * 0.3); height: parent.height
        Cover {
            id: art
            anchors.verticalCenter: parent.verticalCenter; width: 60; height: 60
            source: bar.now ? bar.now.image : ""
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bar.app.toggleSide("now") }
        }
        Column {
            x: art.width + 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 40
            T { width: parent.width; height: 20; elide: Text.ElideRight; font.pixelSize: 14; font.weight: Font.Medium
                text: bar.now ? bar.now.name : Music.auth === "none" ? "Not logged in to Spotify" : "Nothing playing"
                font.underline: titleHit.containsMouse && !!bar.now
                MouseArea { id: titleHit; anchors.fill: parent; enabled: !!bar.now; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: bar.app.open({ kind: "album", uri: bar.now.albumUri, name: bar.now.album }) } }
            Links { width: parent.width; people: bar.now ? bar.now.artists : []; app: bar.app }
            T { visible: !bar.now; text: Music.auth === "none" ? "Run hc-music login in a terminal" : "Pick something to play"; font.pixelSize: 12; color: Theme.muted }
        }
        IconHit { visible: !!bar.now; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            icon: "heart"; filled: !!bar.now && Music.isLiked(bar.now.uri); tint: filled ? Theme.accent : Theme.muted
            tip: filled ? "Remove from Liked Songs" : "Save to Liked Songs"; onClicked: Music.setLiked(bar.now.uri, !filled) }
    }

    // ---- controls and seek bar ----
    Item {
        id: mid
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(620, parent.width - song.width - right.width - 60); height: parent.height
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 12; spacing: 14
            IconHit { anchors.verticalCenter: parent.verticalCenter; icon: "shuffle"; on: Music.playback.shuffle; tip: Music.playback.shuffle ? "Shuffle off" : "Shuffle"
                onClicked: Music.setShuffle(!Music.playback.shuffle) }
            IconHit { anchors.verticalCenter: parent.verticalCenter; icon: "skip-back"; filled: true; size: 18; tint: hot ? Theme.fg : Qt.tint(Theme.fg, Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.25)); tip: "Previous"
                property bool hot: false; onClicked: Music.prev() }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 38; height: 38
                color: Theme.fg
                scale: ph.pressed ? 0.92 : ph.containsMouse ? 1.06 : 1
                Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
                Icon { anchors.centerIn: parent; name: Music.playing ? "pause-fill" : "play-fill"; size: 18; color: Theme.bg }
                MouseArea { id: ph; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.toggle() }
            }
            IconHit { anchors.verticalCenter: parent.verticalCenter; icon: "skip-forward"; filled: true; size: 18; tint: Qt.tint(Theme.fg, Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.25)); tip: "Next"
                onClicked: Music.next() }
            IconHit { anchors.verticalCenter: parent.verticalCenter; icon: Music.playback.repeat === "track" ? "repeat-once" : "repeat"; on: Music.playback.repeat !== "off"
                tip: Music.playback.repeat === "off" ? "Repeat" : Music.playback.repeat === "context" ? "Repeat one" : "Repeat off"; onClicked: Music.cycleRepeat() }
        }
        // seek bar: drag to scrub, let go to jump
        Item {
            id: seek
            y: 58; width: parent.width; height: 20
            property real preview: -1
            readonly property real shown: preview >= 0 ? preview : Music.position
            T { width: 44; height: parent.height; horizontalAlignment: Text.AlignRight; text: Music.time(seek.shown); font.pixelSize: 11; color: Theme.muted }
            T { anchors.right: parent.right; width: 44; height: parent.height; text: Music.time(Music.duration); font.pixelSize: 11; color: Theme.muted }
            Item {
                id: track
                x: 54; width: parent.width - 108; height: parent.height
                readonly property real share: Music.duration ? Math.max(0, Math.min(1, seek.shown / Music.duration)) : 0
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: sm.containsMouse || sm.pressed ? 6 : 4; color: Theme.raised
                    Behavior on height { NumberAnimation { duration: Theme.fast } }
                    Rectangle { height: parent.height; width: parent.width * track.share; color: sm.containsMouse || sm.pressed ? Theme.accent : Theme.fg } }
                Rectangle { visible: sm.containsMouse || sm.pressed; x: track.share * track.width - 6; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; color: Theme.fg }
                MouseArea {
                    id: sm
                    anchors.fill: parent; anchors.topMargin: -4; anchors.bottomMargin: -4
                    enabled: Music.duration > 0
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor; preventStealing: true
                    function at(x) { return Math.max(0, Math.min(1, x / track.width)) * Music.duration; }
                    onPressed: m => seek.preview = at(m.x)
                    onPositionChanged: m => { if (pressed) seek.preview = at(m.x); }
                    onReleased: { Music.seek(seek.preview); seek.preview = -1; }
                }
            }
        }
    }

    // ---- side panels, equalizer, device, volume ----
    Row {
        id: right
        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 4
        IconHit { anchors.verticalCenter: parent.verticalCenter; icon: "vinyl-record"; on: bar.app.sideOpen("now"); tip: "Now playing"; onClicked: bar.app.toggleSide("now") }
        IconHit { anchors.verticalCenter: parent.verticalCenter; icon: "microphone-stage"; on: bar.app.sideOpen("lyrics"); tip: "Lyrics"; onClicked: bar.app.toggleSide("lyrics") }
        IconHit { anchors.verticalCenter: parent.verticalCenter; icon: "queue"; on: bar.app.sideOpen("queue"); tip: "Queue"; onClicked: bar.app.toggleSide("queue") }
        IconHit { anchors.verticalCenter: parent.verticalCenter; icon: Music.playback.device ? Music.deviceIcon(Music.playback.device.type) : "devices"; on: bar.app.sideOpen("devices")
            tip: Music.playback.device ? "Playing on " + Music.playback.device.name : "Devices"; onClicked: bar.app.toggleSide("devices") }
        IconHit { anchors.verticalCenter: parent.verticalCenter; icon: "sliders-horizontal"; on: bar.app.here.page === "eq"; dot: Music.eq.on; tip: Music.eq.on ? "Equalizer: " + Music.eq.preset : "Equalizer"
            onClicked: bar.app.here.page === "eq" ? bar.app.back() : bar.app.go("eq") }
        Item { width: 6; height: 1 }
        // volume: the Spotify device's own, else this PC's
        Item {
            id: vol
            readonly property bool spotify: Music.playback.volume !== null && Music.playback.volume !== undefined
            readonly property int value: spotify ? Music.playback.volume : Audio.percent
            property int before: 50
            anchors.verticalCenter: parent.verticalCenter; width: 150; height: 28
            IconHit { anchors.verticalCenter: parent.verticalCenter; tip: vol.spotify ? "Spotify volume" : "Volume"
                icon: vol.value === 0 ? "speaker-x" : vol.value < 40 ? "speaker-low" : "speaker-high"
                onClicked: { if (vol.value > 0) { vol.before = vol.value; vol.set(0); } else vol.set(vol.before || 50); } }
            function set(p) { if (vol.spotify) Music.setVolume(p); else Audio.setVolume(p); }
            Item {
                id: vt
                x: 34; width: parent.width - 34; height: parent.height
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: vm.containsMouse || vm.pressed ? 6 : 4; color: Theme.raised
                    Behavior on height { NumberAnimation { duration: Theme.fast } }
                    Rectangle { height: parent.height; width: parent.width * vol.value / 100; color: vm.containsMouse || vm.pressed ? Theme.accent : Theme.fg
                        Behavior on width { enabled: !vm.pressed; NumberAnimation { duration: Theme.fast } } } }
                Rectangle { visible: vm.containsMouse || vm.pressed; x: vt.width * vol.value / 100 - 6; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; color: Theme.fg }
                MouseArea {
                    id: vm
                    anchors.fill: parent
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor; preventStealing: true
                    function at(x) { return Math.round(Math.max(0, Math.min(1, x / vt.width)) * 100); }
                    onPressed: m => vol.set(at(m.x))
                    onPositionChanged: m => { if (pressed) vol.set(at(m.x)); }
                    onWheel: w => vol.set(Math.max(0, Math.min(100, vol.value + (w.angleDelta.y > 0 ? 5 : -5))))
                }
                Tip { target: vt; text: vol.value + "%"; show: vm.containsMouse || vm.pressed }
            }
        }
    }
}
