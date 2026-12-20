import QtQuick

// The left column: Home and Search, then Your Library: Playlists / Albums / Artists chips, a filter, how
// to sort it (Recents, Recently added, Alphabetical, Creator), list or grid, and the list itself.
Panel {
    id: side
    property var app
    inset: 0

    readonly property string kind: Music.prefs.libraryKind
    readonly property string sort: Music.prefs.librarySort
    readonly property bool grid: Music.prefs.libraryGrid
    property string filter: ""
    readonly property var sorts: [["recents", "Recents"], ["added", "Recently added"], ["alpha", "Alphabetical"], ["creator", "Creator"]]
    readonly property string sortName: (sorts.find(s => s[0] === sort) || sorts[0])[1]

    readonly property var items: {
        const lib = Music.library;
        let list = [];
        if (!kind || kind === "playlist") list = list.concat(lib.playlists || []);
        if (!kind || kind === "album") list = list.concat(lib.albums || []);
        if (!kind || kind === "artist") list = list.concat(lib.artists || []);
        const f = filter.trim().toLowerCase();
        if (f) list = list.filter(i => (i.name + " " + (i.sub || "")).toLowerCase().indexOf(f) >= 0);
        // "added": albums know when; playlists come newest first from Spotify; artists have no date
        const added = i => i.added || (i.kind === "playlist" ? "~" + String(9999 - i.order).padStart(4, "0") : "");
        const creator = i => (i.kind === "playlist" ? i.owner : i.kind === "album" ? i.sub : i.name || "").toLowerCase();
        const by = {
            recents: (a, b) => (b.played || "").localeCompare(a.played || "") || added(b).localeCompare(added(a)),
            added: (a, b) => added(b).localeCompare(added(a)),
            alpha: (a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()),
            creator: (a, b) => creator(a).localeCompare(creator(b)) || a.name.toLowerCase().localeCompare(b.name.toLowerCase()),
        }[sort] || ((a, b) => 0);
        list = list.slice().sort(by);
        // Liked Songs sits on top, as in Spotify
        if ((!kind || kind === "playlist") && (!f || "liked songs".indexOf(f) >= 0))
            list.unshift({ kind: "liked", uri: "spotify:collection", name: "Liked Songs", sub: "Playlist · " + Music.library.liked + " songs", pinned: true });
        return list;
    }

    // ---- Home / Search ----
    Column {
        id: top
        x: 8; y: 8; width: parent.width - 16; spacing: 2
        Nav { icon: "house"; text: "Home"; on: side.app.here.page === "home"; onClicked: side.app.go("home") }
        Nav { icon: "magnifying-glass"; text: "Search"; on: side.app.here.page === "search"; onClicked: side.app.focusSearch() }
        Nav { icon: "sliders-horizontal"; text: "Equalizer"; on: side.app.here.page === "eq"; onClicked: side.app.go("eq")
            badge: Music.eq.on ? "On" : "" }
        Nav { icon: "speaker-high"; text: "Sound"; on: side.app.here.page === "sound"; onClicked: side.app.go("sound") }
    }
    Rule { y: top.y + top.height + 8; width: parent.width }

    // ---- Your Library ----
    Item {
        id: head
        y: top.y + top.height + 17; width: parent.width; height: 40
        Row {
            x: 16; height: parent.height; spacing: 10
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "books"; size: 18; color: Theme.fg }
            T { height: parent.height; text: "Your Library"; font.pixelSize: 14; font.weight: Font.Medium }
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 2
            IconHit { icon: "arrows-clockwise"; tip: "Reload"; onClicked: Music.loadLibrary()
                RotationAnimation on rotation { running: Music.libraryLoading; loops: Animation.Infinite; from: 0; to: 360; duration: 900 } }
            IconHit { icon: side.grid ? "list-bullets" : "grid-four"; tip: side.grid ? "List" : "Grid"; onClicked: Music.prefs.libraryGrid = !side.grid }
        }
    }
    Flow {
        id: chips
        x: 12; y: head.y + head.height + 2; width: parent.width - 24; spacing: 6
        Repeater {
            model: [["playlist", "Playlists"], ["album", "Albums"], ["artist", "Artists"]]
            Btn { required property var modelData; h: 28; text: modelData[1]; on: side.kind === modelData[0]
                visible: side.kind === "" || side.kind === modelData[0]
                onClicked: Music.prefs.libraryKind = side.kind === modelData[0] ? "" : modelData[0] }
        }
        Btn { visible: side.kind !== ""; h: 28; icon: "x"; onClicked: Music.prefs.libraryKind = "" }
    }
    Item {
        id: tools
        x: 8; y: chips.y + chips.height + 8; width: parent.width - 16; height: 32
        Rectangle {
            id: filterBox
            width: filterIn.activeFocus || side.filter ? parent.width - sortBtn.width - 8 : 32; height: 32
            Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
            color: filterIn.activeFocus || side.filter ? Theme.raised : "transparent"
            border.width: filterIn.activeFocus ? 1 : 0; border.color: Theme.accent
            Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; name: "magnifying-glass"; size: 15; color: fh.containsMouse || filterIn.activeFocus ? Theme.fg : Theme.muted }
            TextInput {
                id: filterIn
                x: 30; width: parent.width - 36; height: parent.height; verticalAlignment: TextInput.AlignVCenter; clip: true
                color: Theme.fg; selectionColor: Theme.accent; font.family: Theme.font; font.pixelSize: 12; selectByMouse: true
                onTextChanged: side.filter = text
                Keys.onEscapePressed: { text = ""; focus = false; }
            }
            T { x: 30; height: parent.height; visible: filterIn.activeFocus && !filterIn.text; text: "Search in Your Library"; color: Theme.muted; font.pixelSize: 12 }
            MouseArea { id: fh; anchors.fill: parent; visible: !filterIn.activeFocus; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: filterIn.forceActiveFocus() }
        }
        Item {
            id: sortBtn
            anchors.right: parent.right; width: sortRow.implicitWidth + 16; height: 32
            Pill { anchors.fill: parent; hot: sh.containsMouse }
            Row {
                id: sortRow; anchors.centerIn: parent; spacing: 6
                T { text: side.sortName; font.pixelSize: 12; color: sh.containsMouse ? Theme.fg : Theme.muted }
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "list-bullets"; size: 14; color: sh.containsMouse ? Theme.fg : Theme.muted }
            }
            MouseArea {
                id: sh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const p = sortBtn.mapToItem(null, sortBtn.width - 240, sortBtn.height + 4);
                    const items = [{ text: "Sort by", disabled: true }].concat(side.sorts.map(s => ({ text: s[1], checked: side.sort === s[0], action: () => Music.prefs.librarySort = s[0] })));
                    items.push({ line: true }, { text: "View as", disabled: true },
                               { text: "List", icon: "list-bullets", checked: !side.grid, action: () => Music.prefs.libraryGrid = false },
                               { text: "Grid", icon: "grid-four", checked: side.grid, action: () => Music.prefs.libraryGrid = true });
                    side.app.menu.open(items, p.x, p.y);
                }
            }
        }
    }

    // ---- the list (or grid) ----
    GridView {
        id: view
        x: 4; y: tools.y + tools.height + 8; width: parent.width - 8; height: parent.height - y - 4
        readonly property int cols: side.grid ? Math.max(2, Math.floor(width / 130)) : 1
        cellWidth: Math.floor(width / cols)
        cellHeight: side.grid ? cellWidth + 44 : 60
        model: side.items
        interactive: false
        clip: true
        WheelScroll { view: view; step: 120 }
        Scrollbar { view: view }
        delegate: Item {
            id: it
            required property var modelData
            readonly property bool open: side.app.here.uri === modelData.uri
            readonly property bool current: Music.playback.context === modelData.uri
            width: view.cellWidth; height: view.cellHeight
            Pill { anchors.fill: parent; anchors.margins: 2; on: false; hot: im.containsMouse || it.open
                color: it.open ? Theme.accentSoft : im.containsMouse ? Theme.hover : "transparent" }
            Cover {
                id: art
                x: side.grid ? 8 : 8; y: side.grid ? 8 : 8
                width: side.grid ? parent.width - 16 : 44; height: width
                source: side.grid ? (it.modelData.image || "") : (it.modelData.imageSmall || it.modelData.image || "")
                round: it.modelData.kind === "artist"
                icon: it.modelData.kind === "artist" ? "user" : it.modelData.kind === "album" ? "vinyl-record" : "playlist"
                Rectangle { anchors.fill: parent; visible: it.modelData.kind === "liked"; color: Theme.accent
                    Icon { anchors.centerIn: parent; name: "heart-fill"; size: Math.round(parent.width * 0.42); color: Theme.accentFg } }
            }
            Column {
                x: side.grid ? 8 : art.x + art.width + 12
                y: side.grid ? art.y + art.height + 4 : (parent.height - height) / 2
                width: side.grid ? parent.width - 16 : parent.width - x - 30
                T { width: parent.width; height: 19; elide: Text.ElideRight; text: it.modelData.name; font.pixelSize: 13
                    color: it.current ? Theme.accent : Theme.fg }
                T { width: parent.width; height: 17; elide: Text.ElideRight; font.pixelSize: 11; color: Theme.muted
                    text: it.modelData.kind === "album" ? "Album · " + it.modelData.sub : it.modelData.sub || "" }
            }
            Icon { visible: it.current && Music.playing && !side.grid; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                name: "speaker-high"; size: 14; color: Theme.accent }
            MouseArea {
                id: im
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: e => {
                    if (e.button === Qt.RightButton) { const p = it.mapToItem(null, e.x, e.y); side.app.cardMenu(it.modelData, p.x, p.y); }
                    else side.app.open(it.modelData);
                }
                onDoubleClicked: e => { if (e.button === Qt.LeftButton) side.app.playItem(it.modelData); }
            }
        }
    }
    T { visible: !Music.libraryLoading && side.items.length === 0; x: 16; y: view.y + 8; width: parent.width - 32; wrapMode: Text.Wrap
        text: side.filter ? "Nothing matches “" + side.filter + "”" : side.kind === "artist" && (Music.library.missing || []).indexOf("artists") >= 0
            ? "Followed artists need a newer login: run hc-music login" : "Nothing here yet"; color: Theme.muted; font.pixelSize: 12 }

    component Nav: Item {
        id: n
        property string icon
        property string text
        property string badge: ""
        property bool on: false
        signal clicked()
        width: parent.width; height: 38
        Pill { anchors.fill: parent; hot: nm.containsMouse }
        Rectangle { visible: n.on; width: 3; height: 20; anchors.verticalCenter: parent.verticalCenter; color: Theme.accent }
        Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: n.icon; size: 18; color: n.on || nm.containsMouse ? Theme.fg : Theme.muted }
        T { x: 44; height: parent.height; text: n.text; font.pixelSize: 14; font.weight: n.on ? Font.Medium : Font.Normal; color: n.on || nm.containsMouse ? Theme.fg : Theme.muted }
        Rectangle { visible: n.badge !== ""; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
            width: bt.implicitWidth + 12; height: 18; color: Theme.accent
            T { id: bt; anchors.centerIn: parent; text: n.badge; font.pixelSize: 10; font.weight: Font.Medium; color: Theme.accentFg } }
        MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: n.clicked() }
    }
}
