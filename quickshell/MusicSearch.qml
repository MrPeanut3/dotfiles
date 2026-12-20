import QtQuick

// Search (the box sits in the window's top row): All / Songs / Artists / Albums / Playlists. Before typing,
// the last searches.
MusicPage {
    id: page
    property var app
    property string query: ""
    property string tab: "all"
    property var results: ({ tracks: [], artists: [], albums: [], playlists: [] })
    property bool loading: false
    property string asked: ""
    onQueryChanged: wait.restart()
    Component.onCompleted: if (query) run()
    Timer { id: wait; interval: 320; onTriggered: page.run() }
    function run() {
        const q = page.query.trim();
        if (!q) { page.results = { tracks: [], artists: [], albums: [], playlists: [] }; page.asked = ""; return; }
        if (q === page.asked) return;
        page.loading = true;
        const asked = q;
        Music.send("search", { q: q }, r => {
            if (!page || page.query.trim() !== asked) return;     // gone, or an older answer
            page.results = r; page.asked = asked; page.loading = false;
            Music.checkLiked(r.tracks.map(t => t.uri));
            remember.restart();
        }, e => { if (page) page.loading = false; Music.say(e); });
    }
    // a search counts as done once you've stopped typing for a while
    Timer { id: remember; interval: 1800; onTriggered: {
        const q = page.asked; if (!q) return;
        Music.prefs.searches = [q].concat((Music.prefs.searches || []).filter(s => s.toLowerCase() !== q.toLowerCase())).slice(0, 12);
    } }
    readonly property bool empty: !page.asked
    readonly property var best: page.results.artists.length && page.results.tracks.length
        && page.results.artists[0].name.toLowerCase() === page.query.trim().toLowerCase() ? page.results.artists[0]
        : page.results.tracks.length ? page.results.tracks[0] : page.results.artists[0]

    // ---- before searching ----
    Column {
        visible: page.empty
        width: parent.width; spacing: 6
        T { x: 10; height: 40; text: (Music.prefs.searches || []).length ? "Recent searches" : "Search for songs, artists, albums and playlists"; font.pixelSize: 20; font.weight: Font.Medium }
        Flow {
            width: parent.width; spacing: 8; leftPadding: 10
            Repeater {
                model: Music.prefs.searches || []
                Btn { required property string modelData; h: 34; icon: "clock-counter-clockwise"; text: modelData; onClicked: page.app.search(modelData) }
            }
        }
    }

    // ---- results ----
    Row {
        visible: !page.empty
        spacing: 6; leftPadding: 10
        Repeater {
            model: [["all", "All"], ["tracks", "Songs"], ["artists", "Artists"], ["albums", "Albums"], ["playlists", "Playlists"]]
            Btn { required property var modelData; h: 32; text: modelData[1]; on: page.tab === modelData[0]; onClicked: page.tab = modelData[0] }
        }
    }
    // All: top result and the first songs side by side, then a shelf of each
    Row {
        visible: !page.empty && page.tab === "all" && !!page.best
        width: parent.width; spacing: 16
        Column {
            width: Math.min(420, parent.width * 0.4); spacing: 8
            T { x: 10; height: 36; text: "Top result"; font.pixelSize: 20; font.weight: Font.Medium }
            Item {
                id: topCard
                width: parent.width; height: 230
                HoverHandler { id: topHov }
                Rectangle { anchors.fill: parent; color: topHov.hovered ? Theme.hover : Theme.raised; Behavior on color { ColorAnimation { duration: Theme.fast } } }
                Cover { x: 20; y: 20; width: 100; height: 100; round: !!page.best && page.best.kind === "artist"
                    source: page.best ? (page.best.imageBig || page.best.image || "") : "" }
                T { x: 20; y: 136; width: parent.width - 40; height: 40; elide: Text.ElideRight; text: page.best ? page.best.name : ""; font.pixelSize: 28; font.weight: Font.Bold }
                T { x: 20; y: 180; width: parent.width - 100; elide: Text.ElideRight; font.pixelSize: 13; color: Theme.muted
                    text: page.best ? (page.best.kind === "track" ? "Song · " + page.best.artist : "Artist") : "" }
                MouseArea { id: topHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: e => {
                        const t = page.best;
                        if (e.button === Qt.RightButton) { const p = topCard.mapToItem(null, e.x, e.y); if (t.kind === "track") page.app.trackMenu(t, p.x, p.y, ""); else page.app.cardMenu(t, p.x, p.y); }
                        else if (t.kind === "track") page.app.open({ kind: "album", uri: t.albumUri, name: t.album });
                        else page.app.open(t);
                    } }
                Rectangle {
                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 20
                    width: 50; height: 50; color: Theme.accent
                    opacity: topHov.hovered ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                    Icon { anchors.centerIn: parent; name: "play-fill"; size: 22; color: Theme.accentFg }
                    MouseArea { id: topPlay; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: page.best.kind === "track" ? Music.play({ uri: page.best.uri, fallback: page.best.albumUri }) : page.app.playItem(page.best) }
                }
            }
        }
        Column {
            width: parent.width - parent.spacing - Math.min(420, parent.width * 0.4)
            T { x: 10; height: 44; text: "Songs"; font.pixelSize: 20; font.weight: Font.Medium }
            Repeater {
                model: page.results.tracks.slice(0, 4)
                MusicTrackRow { width: parent.width; app: page.app; list: page.results.tracks; showAlbum: false }
            }
        }
    }
    MusicShelf { visible: !page.empty && page.tab === "all" && items.length > 0; width: parent.width; title: "Artists"; items: page.results.artists; app: page.app }
    MusicShelf { visible: !page.empty && page.tab === "all" && items.length > 0; width: parent.width; title: "Albums"; items: page.results.albums; app: page.app }
    MusicShelf { visible: !page.empty && page.tab === "all" && items.length > 0; width: parent.width; title: "Playlists"; items: page.results.playlists; app: page.app }
    // one kind at a time
    Column {
        visible: !page.empty && page.tab === "tracks"
        width: parent.width
        MusicTrackHead { width: parent.width; sortable: false; showAlbum: true }
        Repeater {
            model: page.tab === "tracks" ? page.results.tracks : []
            MusicTrackRow { width: parent.width; app: page.app; list: page.results.tracks }
        }
    }
    MusicShelf { visible: !page.empty && page.tab !== "all" && page.tab !== "tracks" && items.length > 0; width: parent.width; all: true
        title: { const t = { artists: "Artists", albums: "Albums", playlists: "Playlists" }[page.tab]; return t || ""; }
        items: page.tab === "artists" ? page.results.artists : page.tab === "albums" ? page.results.albums : page.tab === "playlists" ? page.results.playlists : [] }
    T { visible: !page.empty && !page.loading && !page.best; x: 10; text: "No results for “" + page.asked + "”"; color: Theme.muted; font.pixelSize: 14 }
}
