import QtQuick

// The right column: Now playing, Queue, Lyrics or Devices (picked from the player's buttons).
Panel {
    id: panel
    property var app
    readonly property string what: Music.prefs.side
    inset: 0
    readonly property string title: ({ now: Music.track ? Music.track.album || "Now playing" : "Now playing", queue: "Queue", lyrics: "Lyrics", devices: "Connect to a device" })[what] || ""

    Item {
        id: head
        width: parent.width; height: 52
        T { x: 16; width: parent.width - 64; height: parent.height; elide: Text.ElideRight; text: panel.title; font.pixelSize: 15; font.weight: Font.Medium }
        IconHit { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; icon: "x"; tip: "Close"; onClicked: Music.prefs.side = "" }
    }
    Loader {
        y: head.height; width: parent.width; height: parent.height - y
        sourceComponent: ({ now: now, queue: queue, lyrics: lyrics, devices: devices })[panel.what] || null
    }

    // ---- now playing: big cover, the song, then what's next ----
    Component {
        id: now
        MusicPage {
            spacing: 14
            Cover { width: parent.width; height: width; source: Music.track ? Music.track.imageBig : ""; icon: "vinyl-record" }
            Item {
                width: parent.width; height: 52
                Column {
                    width: parent.width - 40
                    T { width: parent.width; height: 30; elide: Text.ElideRight; text: Music.track ? Music.track.name : "Nothing playing"; font.pixelSize: 22; font.weight: Font.Bold }
                    Links { width: parent.width; people: Music.track ? Music.track.artists : []; app: panel.app; size: 14 }
                }
                IconHit { visible: !!Music.track; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; icon: "heart"; size: 20; box: 34
                    filled: !!Music.track && Music.isLiked(Music.track.uri); tint: filled ? Theme.accent : Theme.muted
                    onClicked: Music.setLiked(Music.track.uri, !filled) }
            }
            Rectangle {
                visible: Music.queue.length > 0
                width: parent.width; height: 120; color: Theme.raised
                T { x: 14; y: 10; text: "Next in queue"; font.pixelSize: 13; font.weight: Font.Medium }
                T { anchors.right: parent.right; anchors.rightMargin: 14; y: 10; text: "Open queue"; font.pixelSize: 12; color: oq.containsMouse ? Theme.fg : Theme.muted; font.underline: oq.containsMouse
                    MouseArea { id: oq; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.prefs.side = "queue" } }
                QueueRow { y: 44; width: parent.width; item: Music.queue[0] || null; n: 1 }
            }
            Component.onCompleted: Music.loadQueue()
        }
    }

    // ---- queue: now playing, then next up (double click skips there) ----
    Component {
        id: queue
        ListView {
            id: ql
            model: Music.queue
            interactive: false; clip: true
            WheelScroll { view: ql; step: 120 }
            Scrollbar { view: ql }
            Component.onCompleted: Music.loadQueue()
            Connections { target: Music; function onSongChanged() { Music.loadQueue(); } }
            header: Column {
                width: ql.width
                T { x: 16; height: 30; text: "Now playing"; font.pixelSize: 13; font.weight: Font.Medium; color: Theme.muted }
                QueueRow { width: parent.width; item: Music.track; n: 0 }
                T { x: 16; height: 44; visible: Music.queue.length > 0; text: "Next up"; font.pixelSize: 13; font.weight: Font.Medium; color: Theme.muted; verticalAlignment: Text.AlignBottom; bottomPadding: 6 }
                T { x: 16; height: 60; visible: Music.queue.length === 0; width: ql.width - 32; wrapMode: Text.Wrap; color: Theme.muted; font.pixelSize: 12
                    text: Music.track ? "Nothing queued. Right click a song and pick Add to queue." : "Nothing playing" }
            }
            delegate: QueueRow { required property var modelData; required property int index; width: ql.width; item: modelData; n: index + 1 }
        }
    }

    // ---- lyrics (LRCLIB): synced lines follow the song; click a line to jump there ----
    Component {
        id: lyrics
        Item {
            id: ly
            property var got: ({ lines: [], synced: false, instrumental: false })
            property bool loading: false
            property string forUri: ""
            readonly property int at: {
                if (!ly.got.synced) return -1;
                let i = -1;
                for (let k = 0; k < ly.got.lines.length; k++) { if (ly.got.lines[k].t <= Music.position + 250) i = k; else break; }
                return i;
            }
            function load() {
                const t = Music.track;
                if (!t || t.uri === ly.forUri) return;
                ly.forUri = t.uri; ly.loading = true; ly.got = { lines: [], synced: false, instrumental: false };
                Music.send("lyrics", { name: t.name, artist: t.artist, album: t.album, duration: t.duration },
                           d => { if (ly && Music.track && Music.track.uri === ly.forUri) { ly.got = d; ly.loading = false; } },
                           e => { if (!ly) return; ly.loading = false; ly.got = { lines: [], synced: false, instrumental: false, error: e }; });
            }
            Component.onCompleted: load()
            Connections { target: Music; function onSongChanged() { ly.load(); } }
            onAtChanged: if (at >= 0) lines.goTo(at)
            ListView {
                id: lines
                anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18
                model: ly.got.lines
                interactive: false; clip: true
                spacing: 10
                topMargin: 20; bottomMargin: height / 2
                WheelScroll { view: lines; step: 120 }
                function goTo(i) {
                    const item = itemAtIndex(i);
                    if (!item) { positionViewAtIndex(i, ListView.Center); return; }
                    glide.to = Math.max(originY - topMargin, Math.min(item.y - height * 0.35, contentHeight - height + originY + bottomMargin));
                    glide.restart();
                }
                NumberAnimation { id: glide; target: lines; property: "contentY"; duration: Theme.slow; easing.type: Easing.OutCubic }
                delegate: T {
                    required property var modelData
                    required property int index
                    readonly property bool now: index === ly.at
                    readonly property bool past: ly.got.synced && index < ly.at
                    width: lines.width; wrapMode: Text.Wrap
                    text: modelData.text || "· · ·"
                    font.pixelSize: ly.got.synced ? 20 : 16; font.weight: Font.Bold
                    color: !ly.got.synced ? Theme.fg : now ? Theme.fg : lh.containsMouse ? Qt.tint(Theme.muted, Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.4)) : past ? Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.7) : Theme.muted
                    scale: now ? 1.0 : 0.98; transformOrigin: Item.Left
                    Behavior on scale { NumberAnimation { duration: Theme.med } }
                    MouseArea { id: lh; anchors.fill: parent; enabled: ly.got.synced; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.seek(modelData.t) }
                }
            }
            T { anchors.centerIn: parent; width: parent.width - 40; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: Theme.muted; font.pixelSize: 13
                visible: ly.got.lines.length === 0
                text: !Music.track ? "Nothing playing" : ly.loading ? "Looking for lyrics…" : ly.got.instrumental ? "Instrumental" : ly.got.error ? ly.got.error : "No lyrics for this song" }
        }
    }

    // ---- devices: Spotify Connect, and where this PC's sound goes ----
    Component {
        id: devices
        MusicPage {
            spacing: 12
            Component.onCompleted: Music.loadDevices()
            Timer { interval: 5000; running: true; repeat: true; onTriggered: Music.loadDevices() }
            // the one playing now
            Rectangle {
                visible: !!Music.playback.device
                width: parent.width; height: 72; color: Theme.accentSoft
                Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; name: Music.playback.device ? Music.deviceIcon(Music.playback.device.type) : "desktop"; size: 30; color: Theme.accent }
                Column {
                    x: 60; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 12
                    T { text: "Current device"; font.pixelSize: 12; color: Theme.muted }
                    T { width: parent.width; elide: Text.ElideRight; text: Music.playback.device ? Music.playback.device.name : ""; font.pixelSize: 16; font.weight: Font.Medium; color: Theme.accent }
                }
            }
            T { text: "Spotify devices"; font.pixelSize: 13; font.weight: Font.Medium; color: Theme.muted }
            Column {
                width: parent.width
                Repeater {
                    model: Music.devices.filter(d => !d.active)
                    Item {
                        id: dv
                        required property var modelData
                        width: parent.width; height: 52
                        Pill { anchors.fill: parent; hot: dm.containsMouse }
                        Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: Music.deviceIcon(dv.modelData.type); size: 22; color: dm.containsMouse ? Theme.fg : Theme.muted }
                        Column {
                            x: 52; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 10
                            T { width: parent.width; elide: Text.ElideRight; text: dv.modelData.name; font.pixelSize: 14 }
                            T { text: dv.modelData.restricted ? "Can't be controlled" : dv.modelData.type; font.pixelSize: 11; color: Theme.muted }
                        }
                        MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !dv.modelData.restricted
                            onClicked: Music.transfer(dv.modelData.id) }
                    }
                }
                T { visible: Music.devices.filter(d => !d.active).length === 0; width: parent.width; wrapMode: Text.Wrap; color: Theme.muted; font.pixelSize: 12
                    text: "No other devices. Open Spotify on your phone or another computer on the same account and it shows up here." }
            }
            Rule { width: parent.width }
            T { text: "Sound on this PC"; font.pixelSize: 13; font.weight: Font.Medium; color: Theme.muted }
            VolumeMenu { width: parent.width }
        }
    }

    component QueueRow: Item {
        id: q
        property var item
        property int n: 0                     // 0 = the one playing
        height: 58
        visible: !!item
        HoverHandler { id: qhov }
        Pill { anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; hot: qhov.hovered }
        Cover { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 42; height: 42; source: q.item ? q.item.image : "" }
        Column {
            x: 68; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 50
            T { width: parent.width; height: 20; elide: Text.ElideRight; text: q.item ? q.item.name : ""; font.pixelSize: 13; color: q.n === 0 ? Theme.accent : Theme.fg }
            T { width: parent.width; height: 17; elide: Text.ElideRight; text: q.item ? q.item.artist : ""; font.pixelSize: 11; color: Theme.muted }
        }
        IconHit { visible: qhov.hovered && q.n > 0; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; icon: "play"
            tip: "Skip to this song"; onClicked: Music.send("queue_skip", { n: q.n }) }
        MouseArea {
            id: qm
            anchors.fill: parent; anchors.rightMargin: 44
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onDoubleClicked: if (q.n > 0) Music.send("queue_skip", { n: q.n })
            onClicked: e => { if (e.button === Qt.RightButton && q.item) { const p = q.mapToItem(null, e.x, e.y); panel.app.trackMenu(q.item, p.x, p.y, ""); } }
        }
    }
}
