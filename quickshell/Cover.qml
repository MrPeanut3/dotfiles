import QtQuick

// An album / playlist / artist picture (a Spotify URL), square, fading in; an icon while there is none.
// `round` for artists.
Item {
    id: c
    property string source: ""
    property string icon: "music-note"
    property bool round: false
    Rectangle { id: base; anchors.fill: parent; color: Theme.raised; radius: c.round ? width / 2 : 0 }
    Icon { anchors.centerIn: parent; visible: img.status !== Image.Ready; name: c.icon; size: Math.max(14, Math.round(c.width * 0.36)); color: Theme.muted }
    Image {
        id: img
        anchors.fill: parent
        source: c.source
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        sourceSize: Qt.size(Math.max(64, c.width * 2), Math.max(64, c.height * 2))
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.med } }
        visible: !c.round
    }
    RoundImage { anchors.fill: parent; visible: c.round; source: c.round ? c.source : ""; radius: width / 2 }
}
