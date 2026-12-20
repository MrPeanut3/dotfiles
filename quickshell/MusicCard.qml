import QtQuick

// An album, playlist or artist as a card: picture (round for artists), name, a quiet second line. On hover
// a play button rises in the corner. Click opens it, right click gives its menu.
Item {
    id: card
    required property var modelData
    property var app
    readonly property bool artist: modelData.kind === "artist"
    readonly property bool current: !!Music.playback.context && Music.playback.context === modelData.uri
    implicitHeight: pic.height + 62

    HoverHandler { id: hov }
    Pill { anchors.fill: parent; hot: hov.hovered }
    MouseArea {
        id: m
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.RightButton) { const p = card.mapToItem(null, e.x, e.y); card.app.cardMenu(card.modelData, p.x, p.y); }
            else card.app.open(card.modelData);
        }
    }
    Cover {
        id: pic
        x: 10; y: 10; width: parent.width - 20; height: width
        source: card.modelData.image; round: card.artist
        icon: card.artist ? "user" : card.modelData.kind === "playlist" ? "playlist" : "vinyl-record"
    }
    // the play button: there while hovered or while this one is playing
    Rectangle {
        id: play
        readonly property bool wanted: hov.hovered || card.current
        width: 44; height: 44
        x: pic.x + pic.width - width - 8
        y: pic.y + pic.height - height - (wanted ? 8 : 0)
        opacity: wanted ? 1 : 0
        color: playHit.containsMouse ? Qt.lighter(Theme.accent, 1.12) : Theme.accent
        Behavior on y { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Icon { anchors.centerIn: parent; name: card.current && Music.playing ? "pause-fill" : "play-fill"; size: 20; color: Theme.accentFg }
        MouseArea { id: playHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: card.current ? Music.toggle() : card.app.playItem(card.modelData) }
    }
    T { x: 10; y: pic.y + pic.height + 8; width: parent.width - 20; height: 20; elide: Text.ElideRight; font.pixelSize: 14
        text: card.modelData.name; color: card.current ? Theme.accent : Theme.fg }
    T { x: 10; y: pic.y + pic.height + 28; width: parent.width - 20; height: 18; elide: Text.ElideRight; font.pixelSize: 12; color: Theme.muted
        text: card.modelData.kind === "album" && card.modelData.released ? Music.year(card.modelData.released) + " · " + (card.modelData.sub || Music.kindName(card.modelData)) : (card.modelData.sub || Music.kindName(card.modelData)) }
}
