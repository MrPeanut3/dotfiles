import QtQuick

// An artist: picture, name and followers, a play button (Spotify plays their popular songs), then their
// albums, singles and what they appear on.
MusicPage {
    id: page
    property var app
    property string uri: ""
    property var seed: ({})
    property var info: seed
    property var got: ({ albums: [], singles: [], appears: [] })
    property bool loading: true
    readonly property bool current: Music.playback.context === page.uri
    function load() {
        page.loading = true; page.info = page.seed; page.got = { albums: [], singles: [], appears: [] }; page.contentY = 0;
        const asked = page.uri;
        Music.send("artist", { uri: asked }, r => { if (!page || page.uri !== asked) return; page.info = Object.assign({}, page.seed, r.info); page.got = r; page.loading = false; },
                   e => { if (page) page.loading = false; Music.say(e); });
    }
    property bool ready: false
    Component.onCompleted: { ready = true; load(); }
    onUriChanged: if (ready) Qt.callLater(load)
    spacing: 20

    Item {
        width: parent.width; height: 250
        Rectangle { anchors.fill: parent; anchors.margins: -12; anchors.topMargin: -16
            gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) } GradientStop { position: 1; color: "transparent" } } }
        Cover { id: pic; x: 12; y: 16; width: 210; height: 210; round: true; icon: "user"; source: page.info.image || "" }
        Column {
            x: pic.x + pic.width + 24; anchors.bottom: pic.bottom; width: parent.width - x - 12; spacing: 6
            T { text: "Artist"; font.pixelSize: 13; font.weight: Font.Medium }
            T { width: parent.width; height: 84; elide: Text.ElideRight; text: page.info.name || ""; font.pixelSize: 72; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 30; font.weight: Font.Bold }
            T { font.pixelSize: 13; color: Theme.muted
                text: [page.info.followers ? page.info.followers.toLocaleString(Qt.locale("en_GB"), "f", 0) + " followers" : "", (page.info.genres || []).slice(0, 3).join(", ")].filter(s => s).join("  ·  ") }
        }
    }
    Row {
        spacing: 16; leftPadding: 12
        Rectangle {
            width: 54; height: 54
            color: ph.containsMouse ? Qt.lighter(Theme.accent, 1.12) : Theme.accent
            scale: ph.pressed ? 0.94 : ph.containsMouse ? 1.04 : 1
            Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
            Icon { anchors.centerIn: parent; name: page.current && Music.playing ? "pause-fill" : "play-fill"; size: 24; color: Theme.accentFg }
            MouseArea { id: ph; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: page.current ? Music.toggle() : Music.play({ context: page.uri }) }
        }
        IconHit { anchors.verticalCenter: parent.verticalCenter; icon: "shuffle"; size: 22; box: 40; on: Music.playback.shuffle; tip: "Shuffle play"
            onClicked: { Music.setShuffle(!Music.playback.shuffle); if (!page.current) Music.play({ context: page.uri }); } }
        IconHit { anchors.verticalCenter: parent.verticalCenter; icon: "dots-three"; size: 22; box: 40
            onClicked: { const p = mapToItem(null, 0, height); page.app.cardMenu(Object.assign({ kind: "artist" }, page.info, { uri: page.uri }), p.x, p.y); } }
    }
    T { visible: page.loading; x: 12; text: "Loading…"; color: Theme.muted }
    MusicShelf { width: parent.width; title: "Albums"; items: page.got.albums; app: page.app; rows: 2 }
    MusicShelf { width: parent.width; title: "Singles and EPs"; items: page.got.singles; app: page.app }
    MusicShelf { width: parent.width; title: "Appears on"; items: page.got.appears; app: page.app }
}
