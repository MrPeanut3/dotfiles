import QtQuick

// One song in a list: number (a play button on hover, moving bars while it plays), cover, title and
// artists, album, date added, like and length. Double click plays, right click or ⋯ opens its menu.
Item {
    id: row
    required property var modelData
    required property int index
    property var app                      // the MusicApp window (menus, opening pages)
    property string contextUri: ""        // the album / playlist it plays in ("" = just these songs)
    property var list: []                 // the songs as shown, for playing on from here
    property bool showCover: true
    property bool showAlbum: true
    property bool showAdded: false
    property bool numbered: false         // an album: its own track numbers instead of the place in the list
    readonly property bool current: !!Music.track && Music.track.uri === modelData.uri
    readonly property bool liked: Music.isLiked(modelData.uri)
    readonly property var cols: MusicCols.of(width, showAlbum, showAdded)
    property var playWith: null           // function(track, index) of the list, else the window plays it

    height: 54
    function playIt() {
        if (row.current) { Music.toggle(); return; }
        if (row.playWith) row.playWith(row.modelData, row.index);
        else row.app.playFrom(row.modelData, row.contextUri, row.list, row.index);
    }
    function menu(x, y) { const p = row.mapToItem(null, x, y); row.app.trackMenu(row.modelData, p.x, p.y, row.contextUri); }

    Pill { anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; hot: hov.hovered }
    // hover from a handler: the row's own buttons (play, like, more) must not take the row's hover away
    HoverHandler { id: hov }
    MouseArea {
        id: m
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onDoubleClicked: e => { if (e.button === Qt.LeftButton) row.playIt(); }
        onClicked: e => { if (e.button === Qt.RightButton) row.menu(e.x, e.y); }
    }

    // # / play / playing
    Item {
        x: row.cols.num; width: 36; height: parent.height
        T { anchors.centerIn: parent; visible: !hov.hovered && !row.current; color: Theme.muted; font.pixelSize: 13
            text: row.numbered ? row.modelData.number : row.index + 1 }
        Bars { anchors.centerIn: parent; visible: row.current && !hov.hovered; moving: Music.playing }
        IconHit { anchors.centerIn: parent; visible: hov.hovered; icon: row.current && Music.playing ? "pause" : "play"; onClicked: row.playIt() }
    }
    // cover, title, artists
    Row {
        x: row.cols.title; width: row.cols.titleW; height: parent.height; spacing: 12
        Cover { visible: row.showCover; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; source: row.modelData.image }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (row.showCover ? 52 : 0)
            T { width: parent.width; height: 20; elide: Text.ElideRight; text: row.modelData.name; font.pixelSize: 14
                color: row.current ? Theme.accent : row.modelData.playable === false ? Theme.muted : Theme.fg }
            Row {
                width: parent.width; spacing: 4; clip: true
                Rectangle { visible: row.modelData.explicit; anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; color: Theme.muted
                    T { anchors.centerIn: parent; text: "E"; font.pixelSize: 10; font.weight: Font.Bold; color: Theme.bg } }
                Links { width: parent.width - 20; people: row.modelData.artists; app: row.app; hot: hov.hovered }
            }
        }
    }
    T { x: row.cols.album; width: row.cols.albumW - 16; visible: row.cols.albumW > 0; height: parent.height; elide: Text.ElideRight; font.pixelSize: 13
        text: row.modelData.album; color: albumHit.containsMouse ? Theme.fg : Theme.muted; font.underline: albumHit.containsMouse
        MouseArea { id: albumHit; width: Math.min(parent.width, parent.contentWidth); height: parent.height; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: row.app.open({ kind: "album", uri: row.modelData.albumUri, name: row.modelData.album }) } }
    T { x: row.cols.added; width: row.cols.addedW; visible: row.cols.addedW > 0; height: parent.height; elide: Text.ElideRight; font.pixelSize: 13
        text: Music.ago(row.modelData.added); color: Theme.muted }
    // like, length, more
    IconHit { x: row.cols.end; anchors.verticalCenter: parent.verticalCenter; visible: row.liked || hov.hovered; icon: "heart"; filled: row.liked
        tint: row.liked ? Theme.accent : Theme.muted; onClicked: Music.setLiked(row.modelData.uri, !row.liked) }
    T { x: row.cols.end + 30; width: 46; height: parent.height; horizontalAlignment: Text.AlignRight; font.pixelSize: 13; color: Theme.muted
        text: Music.time(row.modelData.duration) }
    IconHit { x: row.cols.end + 82; anchors.verticalCenter: parent.verticalCenter; visible: hov.hovered; icon: "dots-three"
        onClicked: row.menu(x + 14, y + 40) }

    // three little bars that bounce while the song plays
    component Bars: Row {
        id: bars
        property bool moving: false
        spacing: 2; height: 14
        Repeater {
            model: 3
            Rectangle {
                required property int index
                anchors.bottom: parent.bottom
                width: 3; color: Theme.accent
                height: 4
                SequentialAnimation on height {
                    running: bars.moving; loops: Animation.Infinite
                    NumberAnimation { to: 14; duration: 260 + index * 90; easing.type: Easing.InOutQuad }
                    NumberAnimation { to: 4; duration: 260 + index * 90; easing.type: Easing.InOutQuad }
                }
            }
        }
    }
}
