import QtQuick

// A playlist, an album or Liked Songs: a big header (picture, name, who, how many, how long), the play /
// shuffle / like buttons, a filter and a sort picker, then the songs. The whole page scrolls.
Item {
    id: page
    property var app
    property string kind: "playlist"          // playlist, album, liked
    property string uri: ""
    property var seed: ({})                   // what the card already knew (name, picture), shown while loading
    property var info: seed
    property var tracks: []
    property bool loading: true
    property string error: ""

    // sort: kept per list (prefs), "order" = the list's own order
    readonly property var saved: Music.prefs.trackSorts[uri] || ["order", true]
    property string key: saved[0]
    property bool up: saved[1]
    function setSort(k, u) {
        page.key = k; page.up = u;
        const s = Object.assign({}, Music.prefs.trackSorts); s[page.uri] = [k, u]; Music.prefs.trackSorts = s;
    }
    property string filter: ""
    readonly property var shown: {
        let list = page.tracks;
        const f = page.filter.trim().toLowerCase();
        if (f) list = list.filter(t => (t.name + " " + t.artist + " " + t.album).toLowerCase().indexOf(f) >= 0);
        if (page.key !== "order") {
            const k = page.key, dir = page.up ? 1 : -1;
            const val = t => k === "artist" ? t.artist.toLowerCase() : k === "name" ? t.name.toLowerCase() : k === "album" ? t.album.toLowerCase() : t[k];
            list = list.slice().sort((a, b) => { const x = val(a), y = val(b); return (x < y ? -1 : x > y ? 1 : a.order - b.order) * dir; });
        } else if (!page.up) list = list.slice().reverse();
        return list;
    }
    readonly property bool reordered: page.filter.trim() !== "" || page.key !== "order" || !page.up
    readonly property bool current: Music.playback.context === page.uri || (page.kind === "liked" && !Music.playback.context && page.tracks.some(t => Music.track && t.uri === Music.track.uri))
    readonly property real total: page.tracks.reduce((s, t) => s + t.duration, 0)

    function load() {
        page.loading = true; page.error = ""; page.tracks = []; page.info = page.seed;
        const asked = page.uri;
        Music.send(page.kind, { uri: page.uri }, r => {
            if (!page || page.uri !== asked) return;     // left, or another list opened meanwhile
            page.info = Object.assign({}, page.seed, r.info);
            page.tracks = r.tracks;
            page.loading = false;
            Music.checkLiked(r.tracks.slice(0, 40).map(t => t.uri));
        }, e => { if (page && page.uri === asked) { page.error = e; page.loading = false; } });
    }
    Component.onCompleted: { ready = true; load(); }
    onUriChanged: if (ready) Qt.callLater(load)      // the same page showing another list (kind may change too)
    property bool ready: false
    Component.onDestruction: ready = false

    // play from a row: in the list's own order Spotify plays the playlist itself; sorted or filtered, the songs as shown
    function playFrom(t, index) {
        if (page.reordered) Music.play({ uris: page.shown.slice(index, index + 300).map(x => x.uri), fallback: page.uri, sorted: true });
        else Music.playTrack(t, page.uri, page.shown, index);
    }
    function playAll(shuffle) {
        if (page.current && !shuffle) { Music.toggle(); return; }
        if (shuffle !== undefined) Music.setShuffle(shuffle);
        if (page.kind === "liked") Music.play({ liked: true });
        else if (page.reordered) Music.play({ uris: page.shown.slice(0, 300).map(x => x.uri), fallback: page.uri, sorted: true });
        else Music.play({ context: page.uri });
    }

    ListView {
        id: songs
        anchors.fill: parent
        interactive: false
        clip: true
        model: page.shown
        WheelScroll { view: songs; step: 110 }
        Scrollbar { view: songs }
        header: Column {
            width: songs.width
            // ---- the header ----
            Item {
                width: parent.width; height: 268
                // a wash of the accent behind the header
                Rectangle { anchors.fill: parent
                    gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) } GradientStop { position: 1; color: "transparent" } } }
                Cover {
                    id: art
                    x: 24; y: 32; width: 210; height: 210
                    source: page.info.image || ""
                    icon: page.kind === "liked" ? "heart" : page.kind === "album" ? "vinyl-record" : "playlist"
                    Rectangle { anchors.fill: parent; visible: page.kind === "liked"; color: Theme.accent
                        Icon { anchors.centerIn: parent; name: "heart-fill"; size: 76; color: Theme.accentFg } }
                }
                Column {
                    x: art.x + art.width + 24; anchors.bottom: art.bottom; width: parent.width - x - 24; spacing: 6
                    T { text: page.kind === "liked" ? "Playlist" : Music.kindName(page.info) || (page.kind === "album" ? "Album" : "Playlist"); font.pixelSize: 13; font.weight: Font.Medium }
                    T { width: parent.width; height: 74; text: page.info.name || ""; elide: Text.ElideRight; font.weight: Font.Bold
                        font.pixelSize: 64; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 28 }
                    T { visible: !!page.info.description; width: parent.width; text: page.info.description || ""; elide: Text.ElideRight; color: Theme.muted; font.pixelSize: 13 }
                    Row {
                        spacing: 6
                        Links { visible: page.kind === "album"; people: page.info.artists || []; app: page.app; size: 13; hot: true }
                        T { visible: page.kind === "playlist" && !!page.info.owner; text: page.info.owner || ""; font.pixelSize: 13; font.weight: Font.Medium }
                        T { font.pixelSize: 13; color: Theme.muted
                            text: [page.kind === "album" ? Music.year(page.info.released) : "",
                                   page.kind === "playlist" && page.info.followers ? page.info.followers.toLocaleString(Qt.locale("en_GB"), "f", 0) + " saves" : "",
                                   page.loading ? "Loading…" : page.tracks.length + (page.tracks.length === 1 ? " song" : " songs"),
                                   page.loading ? "" : Music.length(page.total)].filter(s => s).map(s => "· " + s).join("  ") }
                    }
                }
            }
            // ---- buttons, filter, sort ----
            Item {
                width: parent.width; height: 76
                Rectangle {
                    id: bigPlay
                    x: 24; anchors.verticalCenter: parent.verticalCenter; width: 54; height: 54
                    color: bigHit.containsMouse ? Qt.lighter(Theme.accent, 1.12) : Theme.accent
                    scale: bigHit.pressed ? 0.94 : bigHit.containsMouse ? 1.04 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
                    Icon { anchors.centerIn: parent; name: page.current && Music.playing ? "pause-fill" : "play-fill"; size: 24; color: Theme.accentFg }
                    MouseArea { id: bigHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.playAll() }
                }
                Row {
                    x: bigPlay.x + bigPlay.width + 16; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    IconHit { icon: "shuffle"; size: 22; box: 40; on: Music.playback.shuffle; tip: "Shuffle play"; onClicked: page.playAll(!Music.playback.shuffle) }
                    IconHit { visible: page.kind === "album"; icon: "heart"; filled: !!page.info.saved; size: 22; box: 40; tint: page.info.saved ? Theme.accent : Theme.muted
                        tip: page.info.saved ? "Remove from your library" : "Save to your library"
                        onClicked: { const on = !page.info.saved; Music.saveAlbum(page.uri, on); page.info = Object.assign({}, page.info, { saved: on }); } }
                    IconHit { icon: "dots-three"; size: 22; box: 40; tip: "More"
                        onClicked: { const p = mapToItem(null, 0, height); page.app.cardMenu(Object.assign({ kind: page.kind }, page.info, { uri: page.uri }), p.x, p.y); } }
                }
                // filter
                Rectangle {
                    id: findBox
                    anchors.right: sortBtn.left; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                    width: find.activeFocus || page.filter ? 220 : 34; height: 32
                    Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                    color: find.activeFocus || page.filter ? Theme.raised : "transparent"
                    border.width: find.activeFocus ? 1 : 0; border.color: Theme.accent
                    Icon { x: 9; anchors.verticalCenter: parent.verticalCenter; name: "magnifying-glass"; size: 16; color: findHit.containsMouse || find.activeFocus ? Theme.fg : Theme.muted }
                    TextInput {
                        id: find
                        x: 32; width: parent.width - 40; height: parent.height; verticalAlignment: TextInput.AlignVCenter; clip: true
                        color: Theme.fg; selectionColor: Theme.accent; font.family: Theme.font; font.pixelSize: 13; selectByMouse: true
                        onTextChanged: page.filter = text
                        Keys.onEscapePressed: { text = ""; focus = false; }
                    }
                    T { x: 32; height: parent.height; visible: find.activeFocus && !find.text; text: "Search in " + (page.kind === "album" ? "album" : "playlist"); color: Theme.muted; font.pixelSize: 13 }
                    MouseArea { id: findHit; anchors.fill: parent; visible: !find.activeFocus; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: find.forceActiveFocus() }
                }
                // sort picker
                Item {
                    id: sortBtn
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    width: sortRow.implicitWidth + 20; height: 32
                    Pill { anchors.fill: parent; hot: sortHit.containsMouse }
                    Row {
                        id: sortRow; anchors.centerIn: parent; spacing: 6
                        T { text: page.sortName(page.key); font.pixelSize: 13; color: sortHit.containsMouse ? Theme.fg : Theme.muted }
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: "list-bullets"; size: 15; color: sortHit.containsMouse ? Theme.fg : Theme.muted }
                    }
                    MouseArea { id: sortHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { const p = sortBtn.mapToItem(null, sortBtn.width - 240, sortBtn.height + 4); page.app.menu.open(page.sortItems(), p.x, p.y); } }
                }
            }
            MusicTrackHead {
                width: parent.width
                showAlbum: page.kind !== "album"; showAdded: page.kind !== "album"
                key: page.key; up: page.up
                onSort: (k, u) => page.setSort(k, u)
            }
            Item { width: 1; height: 8 }
            T { visible: page.loading || page.error !== "" || (!page.loading && page.shown.length === 0); x: 24; height: 60; font.pixelSize: 13; color: Theme.muted
                text: page.error || (page.loading ? "Loading…" : page.filter ? "Nothing matches “" + page.filter + "”" : "No songs here yet") }
        }
        delegate: MusicTrackRow {
            width: songs.width
            app: page.app
            contextUri: page.kind === "liked" ? "spotify:collection" : page.uri
            list: page.shown
            showCover: page.kind !== "album"
            showAlbum: page.kind !== "album"
            showAdded: page.kind !== "album"
            numbered: page.kind === "album" && !page.reordered
            playWith: (t, i) => page.playFrom(t, i)
        }
        footer: Column {
            width: songs.width
            visible: page.kind === "album" && !page.loading
            topPadding: 24; bottomPadding: 32; leftPadding: 24
            T { visible: !!page.info.released; text: page.info.released ? new Date(page.info.released).toLocaleDateString(Qt.locale("en_GB"), "d MMMM yyyy") : ""; font.pixelSize: 13; color: Theme.muted }
            T { visible: !!page.info.copyright; width: parent.width - 48; text: page.info.copyright || ""; elide: Text.ElideRight; font.pixelSize: 11; color: Theme.muted }
        }
    }

    function sortName(k) { return { order: page.up ? "Custom order" : "Custom order (reversed)", name: "Title", artist: "Artist", album: "Album", added: "Date added", duration: "Duration" }[k] || "Custom order"; }
    function sortItems() {
        const keys = page.kind === "album" ? ["order", "name", "artist", "duration"] : ["order", "name", "artist", "album", "added", "duration"];
        const items = keys.map(k => ({ text: k === "order" ? "Custom order" : page.sortName(k), checked: page.key === k,
                                       action: () => page.setSort(k, page.key === k ? page.up : k !== "added") }));
        items.push({ line: true });
        items.push({ text: "Ascending", icon: "caret-up", checked: page.up, action: () => page.setSort(page.key, true) });
        items.push({ text: "Descending", icon: "caret-down", checked: !page.up, action: () => page.setSort(page.key, false) });
        return items;
    }
}
