import QtQuick
import Quickshell

// Music: a real window (Super+U, Super+C closes it) for Spotify and this PC's sound, in the shell's look.
// Library on the left, the page in the middle, Now playing / Queue / Lyrics / Devices on the right, the
// player along the bottom. Data: Music.qml (bin/hc-music). Design: design/music/spec.md.
FloatingWindow {
    id: win
    title: "Music"
    implicitWidth: 1320
    implicitHeight: 820
    minimumSize: Qt.size(1000, 640)
    color: Theme.bg
    onVisibleChanged: if (!visible) Shell.music = false

    // ---- pages: a history like a browser's ----
    property var stack: [{ page: "home" }]
    property int at: 0
    readonly property var here: stack[at]
    function go(page, args) {
        const next = Object.assign({ page: page }, args || {});
        const cur = win.stack[win.at];
        if (cur.page === next.page && (cur.uri || "") === (next.uri || "")) return;
        win.stack = win.stack.slice(0, win.at + 1).concat([next]).slice(-40);
        win.at = win.stack.length - 1;
    }
    function back() { if (win.at > 0) win.at--; }
    function forward() { if (win.at < win.stack.length - 1) win.at++; }
    function open(item) {
        if (!item || !item.uri) return;
        if (item.kind === "liked") go("liked", { uri: "spotify:collection", seed: item });
        else if (item.kind === "album" || item.kind === "playlist" || item.kind === "artist") go(item.kind, { uri: item.uri, seed: item });
        else if (item.kind === "track") go("album", { uri: item.albumUri, seed: { name: item.album } });
    }
    function playItem(item) {
        if (item.kind === "liked") Music.play({ liked: true });
        else if (item.kind === "track") Music.play({ uri: item.uri, fallback: item.albumUri });
        else Music.play({ context: item.uri });
    }
    function playFrom(t, contextUri, list, index) { Music.playTrack(t, contextUri, list, index); }
    // a side panel button: shows that panel, or hides it when it's the one on screen
    function toggleSide(what) {
        const open = win.sideOpen(what);
        win.sideAsked = true;
        Music.prefs.side = open ? "" : what;
    }
    function sideOpen(what) { return Music.prefs.side === what && (win.sideShown || win.sideFloats); }
    property bool sideAsked: false        // a narrow window shows the side panel (floating over the page) only once asked for
    function search(text) { searchBox.text = text; go("search"); }
    function focusSearch() { go("search"); searchBox.forceActiveFocus(); searchBox.selectAll(); }

    // ---- menus ----
    property alias menu: menu
    function trackMenu(t, x, y, contextUri) {
        const liked = Music.isLiked(t.uri);
        const lists = (Music.library.playlists || []).filter(p => !Music.library.userId || p.ownerId === Music.library.userId);
        const items = [
            { text: "Play", icon: "play", action: () => Music.play({ uri: t.uri, fallback: t.albumUri }) },
            { text: "Add to queue", icon: "list-plus", action: () => Music.addToQueue(t.uri) },
            { line: true },
            { text: liked ? "Remove from Liked Songs" : "Save to Liked Songs", icon: "heart", action: () => Music.setLiked(t.uri, !liked) },
            { text: "Add to playlist", icon: "plus", items: lists.length ? lists.map(p => ({ text: p.name, icon: "playlist", action: () => Music.addToPlaylist(p, [t.uri]) }))
                                                                          : [{ text: "No playlists of yours", disabled: true }] },
            { line: true },
        ];
        if (t.albumUri) items.push({ text: "Go to album", icon: "vinyl-record", action: () => win.open({ kind: "album", uri: t.albumUri, name: t.album }) });
        if ((t.artists || []).length === 1) items.push({ text: "Go to artist", icon: "user", action: () => win.open({ kind: "artist", uri: t.artists[0].uri, name: t.artists[0].name }) });
        else if ((t.artists || []).length > 1) items.push({ text: "Go to artist", icon: "user", items: t.artists.map(a => ({ text: a.name, icon: "user", action: () => win.open({ kind: "artist", uri: a.uri, name: a.name }) })) });
        items.push({ line: true }, { text: "Copy song link", icon: "link", action: () => Music.copyLink(t.uri) });
        menu.open(items, x, y);
    }
    function cardMenu(item, x, y) {
        const items = [
            { text: "Play", icon: "play", action: () => win.playItem(item) },
            { text: "Shuffle play", icon: "shuffle", action: () => { Music.setShuffle(true); win.playItem(item); } },
            { text: "Open", icon: "caret-right", action: () => win.open(item) },
        ];
        if (item.kind === "album") {
            const saved = (Music.library.albums || []).some(a => a.uri === item.uri);
            items.push({ line: true }, { text: saved ? "Remove from your library" : "Save to your library", icon: "heart", action: () => Music.saveAlbum(item.uri, !saved) });
        }
        if (item.kind !== "liked") items.push({ line: true }, { text: "Copy link", icon: "link", action: () => Music.copyLink(item.uri) });
        menu.open(items, x, y);
    }

    // ---- keys (a text box keeps the ones it types with) ----
    Shortcut { sequence: "Space"; onActivated: Music.toggle() }
    Shortcut { sequence: "Ctrl+F"; onActivated: win.focusSearch() }
    Shortcut { sequence: "Ctrl+K"; onActivated: win.focusSearch() }
    Shortcut { sequence: "Alt+Left"; onActivated: win.back() }
    Shortcut { sequence: "Alt+Right"; onActivated: win.forward() }
    Shortcut { sequence: "Ctrl+Right"; onActivated: Music.next() }
    Shortcut { sequence: "Ctrl+Left"; onActivated: Music.prev() }
    Shortcut { sequence: "Ctrl+Up"; onActivated: Music.setVolume((Music.playback.volume || 0) + 10) }
    Shortcut { sequence: "Ctrl+Down"; onActivated: Music.setVolume((Music.playback.volume || 0) - 10) }
    Shortcut { sequence: "Ctrl+S"; onActivated: Music.setShuffle(!Music.playback.shuffle) }
    Shortcut { sequence: "Ctrl+R"; onActivated: Music.cycleRepeat() }
    Shortcut { sequence: "Ctrl+L"; onActivated: if (Music.track) Music.setLiked(Music.track.uri, !Music.isLiked(Music.track.uri)) }
    Shortcut { sequence: "Ctrl+Q"; onActivated: win.toggleSide("queue") }
    Shortcut { sequence: "Ctrl+E"; onActivated: win.here.page === "eq" ? win.back() : win.go("eq") }
    Shortcut {
        sequence: "Escape"
        onActivated: {
            const f = main.Window.activeFocusItem;
            if (menu.shown) menu.close();
            else if (f && f.hasOwnProperty("selectByMouse")) { if (f.text) f.text = ""; else f.focus = false; }   // a text box: clear it, then leave it
            else if (win.sideFloats) Music.prefs.side = "";
            else if (win.at > 0) win.back();
        }
    }

    readonly property int g: Theme.gap
    readonly property bool wide: width >= 1240                    // room to keep the side panel beside the page
    readonly property bool sideShown: Music.prefs.side !== "" && wide
    readonly property bool sideFloats: Music.prefs.side !== "" && !wide && sideAsked

    MusicSide {
        id: library
        app: win
        x: win.g; y: win.g
        width: win.width >= 1400 ? 300 : 250
        height: player.y - win.g * 2
    }
    MusicPanel {
        id: panel
        app: win
        z: 2
        visible: win.sideShown || win.sideFloats
        width: win.width >= 1400 ? 340 : 310
        x: win.width - width - win.g; y: win.g
        height: player.y - win.g * 2
        color: win.sideFloats ? Theme.bg : Theme.surface
    }
    Panel {
        id: main
        inset: 0
        x: library.x + library.width + win.g; y: win.g
        width: (win.sideShown ? panel.x : win.width) - x - win.g
        height: player.y - win.g * 2

        // top row: back / forward and search
        Item {
            id: topRow
            width: parent.width; height: 54
            Row {
                x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                IconHit { icon: "caret-left"; size: 18; box: 32; tint: win.at > 0 ? Theme.fg : Theme.line; tip: "Back"; onClicked: win.back() }
                IconHit { icon: "caret-right"; size: 18; box: 32; tint: win.at < win.stack.length - 1 ? Theme.fg : Theme.line; tip: "Forward"; onClicked: win.forward() }
            }
            Rectangle {
                id: box
                anchors.horizontalCenter: parent.horizontalCenter; anchors.verticalCenter: parent.verticalCenter
                width: Math.max(160, Math.min(440, parent.width - 2 * Math.max(96, loginRow.width + 24))); height: 36
                color: Theme.raised; border.width: searchBox.activeFocus ? 2 : 1; border.color: searchBox.activeFocus ? Theme.accent : Theme.line
                Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: "magnifying-glass"; size: 18; color: searchBox.activeFocus ? Theme.fg : Theme.muted }
                TextInput {
                    id: searchBox
                    x: 40; width: parent.width - 76; height: parent.height
                    verticalAlignment: TextInput.AlignVCenter; clip: true
                    color: Theme.fg; selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                    font.family: Theme.font; font.pixelSize: 14; selectByMouse: true
                    onTextChanged: if (text !== "" && win.here.page !== "search") win.go("search")
                    onActiveFocusChanged: if (activeFocus && win.here.page !== "search") win.go("search")
                    Keys.onEscapePressed: { if (text) text = ""; else focus = false; }
                }
                T { x: 40; height: parent.height; visible: !searchBox.text; text: "What do you want to play?"; color: Theme.muted; font.pixelSize: 14 }
                IconHit { visible: searchBox.text !== ""; anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; icon: "x"; onClicked: searchBox.text = "" }
            }
            Row {
                id: loginRow
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Rectangle {
                    id: loginBtn
                    visible: Music.auth === "pluck" || Music.auth === "none"
                    width: lt.implicitWidth + 20; height: 28; color: lh.containsMouse ? Theme.hover : "transparent"; border.width: 1; border.color: Theme.line
                    T { id: lt; anchors.centerIn: parent; text: Music.auth === "none" ? "Log in" : "Using Pluck's login"; font.pixelSize: 12; color: Theme.muted }
                    MouseArea { id: lh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.send("login", {}, () => Music.say("Log in in your browser, then reopen Music")) }
                    Tip { target: loginBtn; text: "Log in to Spotify for followed artists and top artists"; show: lh.containsMouse }
                }
            }
        }
        // the page
        Item {
            id: pages
            y: topRow.height; width: parent.width; height: parent.height - y
            clip: true
            Loader {
                id: pageLoader
                anchors.fill: parent
                // a new page fades and rises in
                opacity: 0
                property real lift: 8
                transform: Translate { y: pageLoader.lift }
                sourceComponent: ({ home: home, search: searchPage, playlist: collection, album: collection, liked: collection, artist: artist, eq: eqPage, sound: soundPage })[win.here.page] || home
                onLoaded: { opacity = 0; lift = 8; rise.restart(); }
                ParallelAnimation {
                    id: rise
                    NumberAnimation { target: pageLoader; property: "opacity"; to: 1; duration: Theme.med; easing.type: Easing.OutCubic }
                    NumberAnimation { target: pageLoader; property: "lift"; to: 0; duration: Theme.med; easing.type: Easing.OutCubic }
                }
            }
        }
    }

    Component { id: home; MusicHome { app: win } }
    Component { id: searchPage; MusicSearch { app: win; query: searchBox.text } }
    Component { id: collection; MusicCollection { app: win; kind: win.here.page; uri: win.here.uri || ""; seed: win.here.seed || ({}) } }
    Component { id: artist; MusicArtist { app: win; uri: win.here.uri || ""; seed: win.here.seed || ({}) } }
    Component { id: eqPage; MusicEq { app: win } }
    Component { id: soundPage; MusicSound { app: win } }

    MusicPlayer {
        id: player
        app: win
        x: win.g; y: win.height - height - win.g
        width: win.width - win.g * 2; height: 92
    }

    // a short message over the player (errors, "Added to queue")
    Rectangle {
        id: toast
        property string text: ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: player.y - height - 12 + (shown ? 0 : 10)
        property bool shown: false
        width: tt.implicitWidth + 32; height: 38
        color: Theme.fg
        opacity: shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on y { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        T { id: tt; anchors.centerIn: parent; text: toast.text; color: Theme.bg; font.pixelSize: 13; font.weight: Font.Medium }
        Timer { id: toastTimer; interval: 2600; onTriggered: toast.shown = false }
        Connections { target: Music; function onToastIdChanged() { toast.text = Music.toast; toast.shown = true; toastTimer.restart(); } }
    }

    MusicMenu { id: menu; anchors.fill: parent }
}
