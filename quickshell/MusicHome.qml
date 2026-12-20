import QtQuick

// Home: a greeting, tiles of what you played last, your recent songs, top artists, playlists and albums.
MusicPage {
    id: page
    property var app
    property var got: ({ recent: [], tracks: [], topArtists: [] })
    property bool loading: true
    Component.onCompleted: Music.send("home", {}, d => { if (!page) return; page.got = d; page.loading = false; Music.checkLiked(d.tracks.map(t => t.uri)); },
                                      e => { if (page) page.loading = false; Music.say(e); })

    readonly property string greeting: { const h = new Date().getHours(); return h < 5 ? "Good night" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening"; }

    Column {
        width: parent.width; spacing: 14
        T { x: 10; text: page.greeting; font.pixelSize: 30; font.weight: Font.Bold }
        // quick tiles: Liked Songs + the last few things played
        Grid {
            id: tiles
            readonly property int cols: width > 900 ? 4 : 2
            width: parent.width; columns: cols; spacing: 8
            Repeater {
                model: [{ kind: "liked", uri: "spotify:collection", name: "Liked Songs", sub: Music.library.liked + " songs" }].concat(page.got.recent.slice(0, tiles.cols * 2 - 1))
                Item {
                    id: tile
                    required property var modelData
                    readonly property bool current: Music.playback.context === modelData.uri
                    width: (tiles.width - (tiles.cols - 1) * 8) / tiles.cols; height: 60
                    HoverHandler { id: thov }
                    Rectangle { anchors.fill: parent; color: thov.hovered ? Theme.hover : Theme.raised; Behavior on color { ColorAnimation { duration: Theme.fast } } }
                    Cover { width: 60; height: 60; source: tile.modelData.imageSmall || tile.modelData.image || ""; round: tile.modelData.kind === "artist"
                        icon: tile.modelData.kind === "artist" ? "user" : "playlist"
                        Rectangle { anchors.fill: parent; visible: tile.modelData.kind === "liked"; color: Theme.accent
                            Icon { anchors.centerIn: parent; name: "heart-fill"; size: 24; color: Theme.accentFg } } }
                    T { x: 72; width: parent.width - x - 56; height: parent.height; elide: Text.ElideRight; text: tile.modelData.name; font.pixelSize: 13; font.weight: Font.Medium
                        color: tile.current ? Theme.accent : Theme.fg }
                    MouseArea { id: th; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: e => { if (e.button === Qt.RightButton) { const p = tile.mapToItem(null, e.x, e.y); page.app.cardMenu(tile.modelData, p.x, p.y); } else page.app.open(tile.modelData); } }
                    Rectangle {
                        anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                        width: 36; height: 36; color: Theme.accent
                        opacity: thov.hovered || tile.current ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                        Icon { anchors.centerIn: parent; name: tile.current && Music.playing ? "pause-fill" : "play-fill"; size: 16; color: Theme.accentFg }
                        MouseArea { id: tp; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: tile.current ? Music.toggle() : page.app.playItem(tile.modelData) }
                    }
                }
            }
        }
    }
    T { visible: page.loading; x: 10; text: "Loading…"; color: Theme.muted }
    MusicShelf { width: parent.width; title: "Jump back in"; items: page.got.recent; app: page.app }
    Column {
        width: parent.width
        visible: page.got.tracks.length > 0
        T { x: 10; height: 40; text: "Recently played songs"; font.pixelSize: 20; font.weight: Font.Medium }
        Repeater {
            model: page.got.tracks.slice(0, 6)
            MusicTrackRow { width: parent.width; app: page.app; list: page.got.tracks; showAdded: false }
        }
    }
    MusicShelf { width: parent.width; title: "Your top artists"; items: page.got.topArtists; app: page.app }
    MusicShelf { width: parent.width; title: "Your playlists"; items: Music.library.playlists; app: page.app }
    MusicShelf { width: parent.width; title: "Saved albums"; items: Music.library.albums; app: page.app }
}
