pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The Music app's data: talks to bin/hc-music (Spotify, lyrics, equalizer) over JSON lines while the
// window is open, keeps what's playing (with a clock between polls), the library, queue and devices.
Singleton {
    id: root

    readonly property string script: Quickshell.env("HC_MUSIC") || (Quickshell.env("HOME") + "/.local/bin/hc-music")
    property bool running: Shell.music

    // what's playing (from GET /me/player)
    property var playback: ({ active: false, playing: false, track: null, progress: 0, shuffle: false, repeat: "off", volume: null, device: null, context: "" })
    readonly property var track: playback.track
    readonly property bool playing: !!playback.playing
    property real syncedAt: 0             // Date.now() when `playback.progress` arrived
    property real position: 0             // ms into the song, ticking between polls
    readonly property real duration: track ? track.duration : 0

    property var queue: []
    property var devices: []
    property var library: ({ playlists: [], albums: [], artists: [], liked: 0, missing: [], user: "" })
    property bool libraryLoading: false
    property var eq: ({ on: false, preset: "Flat", bands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], scope: "music", freqs: [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000], presets: [], running: false })
    property string auth: ""              // own, pluck or none
    property var liked: ({})              // track uri -> liked
    property string toast: ""             // a short message at the bottom (errors and confirmations)
    property int toastId: 0

    // window prefs, kept between runs
    property alias prefs: prefsAdapter

    // ---- talking to the backend ----
    property int nextId: 1
    property var waiting: ({})
    function send(cmd, args, done, failed) {
        if (!proc.running) { if (failed) failed("not running"); return; }
        const id = root.nextId++;
        const msg = Object.assign({ id: id, cmd: cmd }, args || {});
        root.waiting[id] = { done: done, failed: failed };
        proc.write(JSON.stringify(msg) + "\n");
    }
    function say(text) { root.toast = text; root.toastId++; }
    function receive(line) {
        let m;
        try { m = JSON.parse(line); } catch (e) { return; }
        if (m.event) { root.handleEvent(m.event, m.data); return; }
        const w = root.waiting[m.id];
        delete root.waiting[m.id];
        if (!w) return;
        if (m.error !== undefined) {
            if (w.failed) w.failed(m.error); else root.say(m.error);
        } else if (w.done) w.done(m.data);
    }
    function handleEvent(name, d) {
        if (name === "playback") root.setPlayback(d);
        else if (name === "auth") root.auth = d.source;
        else if (name === "error" && d.status !== 0) root.say(d.message);
    }
    function setPlayback(p) {
        const old = root.track ? root.track.uri : "";
        root.playback = p;
        root.syncedAt = Date.now();
        root.position = p.progress || 0;
        if (p.track) { const l = Object.assign({}, root.liked); l[p.track.uri] = !!p.track.liked; root.liked = l; }
        if ((p.track ? p.track.uri : "") !== old) root.songChanged();
        if (p.device) root.markDevice(p.device);
    }
    signal songChanged()

    // ---- player ----
    function toggle() { root.optimistic({ playing: !root.playing }); send("toggle"); }
    function next() { send("next"); }
    function prev() {
        // like Spotify: past 3 s, back to the start of the song
        if (root.position > 3000) seek(0); else send("prev");
    }
    function seek(ms) { root.optimistic({ progress: Math.max(0, Math.min(root.duration, ms)) }); send("seek", { ms: Math.round(ms) }); }
    function setShuffle(on) { root.optimistic({ shuffle: on }); send("shuffle", { on: on }); }
    function cycleRepeat() {
        const nextMode = { off: "context", context: "track", track: "off" }[root.playback.repeat] || "off";
        root.optimistic({ repeat: nextMode });
        send("repeat", { mode: nextMode });
    }
    property var volumeGoal: null
    function setVolume(p) {
        p = Math.max(0, Math.min(100, Math.round(p)));
        root.optimistic({ volume: p });
        root.volumeGoal = p;
        volumeSend.restart();
    }
    Timer { id: volumeSend; interval: 120; onTriggered: if (root.volumeGoal !== null) { root.send("volume", { percent: root.volumeGoal }); root.volumeGoal = null; } }
    function optimistic(change) {
        const p = Object.assign({}, root.playback, change);
        if (change.progress !== undefined) { root.syncedAt = Date.now(); root.position = change.progress; }
        root.playback = p;
    }
    // play: a context (album/playlist/artist), a track inside one, a list of tracks, or Liked Songs
    function play(args) {
        send("play", args, r => { if (r && r.fallback && args.sorted) root.say("This device plays the list in its own order"); });
    }
    function playTrack(t, contextUri, list, index) {
        if (contextUri === "spotify:collection") play({ liked: true, uri: t.uri });
        else if (contextUri && !contextUri.startsWith("spotify:artist")) play({ context: contextUri, uri: t.uri });
        else if (list && list.length) play({ uris: list.slice(index, index + 300).map(x => x.uri), fallback: t.albumUri });
        else play({ uri: t.uri, fallback: t.albumUri });
    }
    function addToQueue(uri) { send("queue_add", { uri: uri }, () => { root.say("Added to queue"); root.loadQueue(); }); }
    function isLiked(uri) { return !!root.liked[uri]; }
    function setLiked(uri, on) {
        const l = Object.assign({}, root.liked); l[uri] = on; root.liked = l;
        send("like", { uri: uri, on: on }, () => { root.say(on ? "Added to Liked Songs" : "Removed from Liked Songs"); root.library = Object.assign({}, root.library, { liked: root.library.liked + (on ? 1 : -1) }); });
    }
    function checkLiked(uris) {
        const ask = uris.filter(u => root.liked[u] === undefined && u.startsWith("spotify:track:")).slice(0, 40);
        if (ask.length) send("contains", { uris: ask }, r => root.liked = Object.assign({}, root.liked, r), () => {});
    }
    function addToPlaylist(playlist, uris) {
        send("add_to_playlist", { playlist: playlist.uri, uris: uris }, () => root.say("Added to " + playlist.name));
    }
    function saveAlbum(uri, on, done) {
        send("like", { uri: uri, on: on }, () => { root.say(on ? "Saved to your library" : "Removed from your library"); root.loadLibrary(); if (done) done(); });
    }
    function copyLink(uri) {
        const parts = uri.split(":");
        if (parts.length < 3) return;
        Quickshell.execDetached(["wl-copy", "https://open.spotify.com/" + parts[1] + "/" + parts[2]]);
        root.say("Link copied");
    }

    // ---- text ----
    function time(ms) {
        const s = Math.max(0, Math.floor((ms || 0) / 1000));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    function length(ms) {        // "1 hr 12 min", "34 min 5 sec"
        const s = Math.round((ms || 0) / 1000), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
        return h ? h + " hr " + m + " min" : m + " min " + (s % 60) + " sec";
    }
    function ago(iso) {          // "3 days ago", or the date after a month
        if (!iso) return "";
        const d = new Date(iso), days = Math.floor((Date.now() - d.getTime()) / 86400000);
        if (days < 1) { const h = Math.floor((Date.now() - d.getTime()) / 3600000); return h < 1 ? "Just now" : h + (h === 1 ? " hour ago" : " hours ago"); }
        if (days < 30) return days + (days === 1 ? " day ago" : " days ago");
        return d.toLocaleDateString(Qt.locale("en_GB"), "d MMM yyyy");
    }
    function year(date) { return (date || "").slice(0, 4); }
    function kindName(item) {
        if (!item) return "";
        if (item.kind === "album") return item.type === "single" ? "Single" : item.type === "compilation" ? "Compilation" : "Album";
        return { playlist: "Playlist", artist: "Artist", liked: "Playlist", track: "Song" }[item.kind] || "";
    }
    function deviceIcon(type) {
        return { Smartphone: "device-mobile", Tablet: "device-mobile", Speaker: "speaker-simple-high", TV: "television", CastAudio: "speaker-simple-high", AVR: "speaker-simple-high" }[type] || "desktop";
    }

    // ---- lists ----
    function loadLibrary() {
        root.libraryLoading = true;
        send("library", {}, l => { root.library = l; root.libraryLoading = false; }, e => { root.libraryLoading = false; root.say(e); });
    }
    function loadQueue() { send("queue", {}, q => root.queue = q.queue, () => {}); }
    function loadDevices() { send("devices", {}, d => root.devices = d, () => {}); }
    function markDevice(dev) {
        if (!root.devices.some(d => d.id === dev.id && d.active)) loadDevices();
    }
    function transfer(id) { send("transfer", { id: id, play: root.playing }, () => root.loadDevices()); }

    // ---- equalizer ----
    function loadEq() { send("eq_status", {}, s => root.eq = s, () => {}); }
    function eqSet(args) {
        root.eq = Object.assign({}, root.eq, args);
        send("eq", args, s => { if (s.error) root.say(s.error); root.eq = Object.assign({}, s, args.bands ? { bands: root.eq.bands } : {}); }, e => root.say(e));
    }
    property var eqPending: null
    function eqBands(bands) {
        root.eq = Object.assign({}, root.eq, { bands: bands, preset: "Custom" });
        root.eqPending = bands;
        eqSend.restart();
    }
    Timer { id: eqSend; interval: 90; onTriggered: if (root.eqPending) { root.send("eq", { bands: root.eqPending }, s => root.eq = Object.assign({}, root.eq, { preset: s.preset, running: s.running })); root.eqPending = null; } }

    // the clock between polls; at the end of a song, ask again
    Timer {
        interval: 250; repeat: true
        running: root.running && root.playing
        onTriggered: {
            root.position = Math.min(root.duration, (root.playback.progress || 0) + (Date.now() - root.syncedAt));
            if (root.duration && root.position >= root.duration - 300 && Date.now() - root.syncedAt > 1500) {
                root.syncedAt = Date.now() + 1500;   // once, not every tick
                proc.write('{"cmd":"poll"}\n');
            }
        }
    }

    onRunningChanged: if (running) starter.restart()
    Timer { id: starter; interval: 300; onTriggered: { root.loadLibrary(); root.loadEq(); root.loadDevices(); } }

    Process {
        id: proc
        running: root.running
        command: [root.script, "serve"]
        stdinEnabled: true
        stdout: SplitParser { onRead: line => root.receive(line) }
        stderr: SplitParser { onRead: line => console.warn("hc-music:", line) }
        onExited: (code) => { root.waiting = ({}); if (root.running && code !== 0) root.say("The music backend stopped (" + code + ")"); }
    }

    FileView {
        id: prefsFile
        path: Theme.stateDir + "/music.json"
        printErrors: false
        watchChanges: false
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: prefsAdapter
            property string libraryKind: ""          // "", playlist, album, artist
            property string librarySort: "recents"   // recents, added, alpha, creator
            property bool libraryGrid: false
            property string side: "now"              // right panel: "", now, queue, lyrics, devices
            property var trackSorts: ({})            // collection uri -> [key, ascending]
            property var searches: []                // the last searches, newest first
        }
    }
}
