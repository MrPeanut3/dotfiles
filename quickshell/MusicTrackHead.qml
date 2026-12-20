import QtQuick

// The header over a song list: # · Title · Album · Date added · length. A click sorts by that column
// (again: the other way, a third time: back to the list's own order).
Item {
    id: h
    property bool showAlbum: true
    property bool showAdded: false
    property bool sortable: true
    property string key: "order"           // order, name, artist, album, added, duration
    property bool up: true
    signal sort(string key, bool up)
    readonly property var cols: MusicCols.of(width, showAlbum, showAdded)
    height: 36

    function pick(k) {
        if (!sortable) return;
        if (h.key !== k) h.sort(k, k !== "added");
        else if (h.up === (k !== "added")) h.sort(k, !h.up);
        else h.sort("order", true);
    }
    Head { x: h.cols.num; width: 36; label: "#"; k: "order"; center: true }
    Head { x: h.cols.title; width: h.cols.titleW; label: "Title"; k: "name" }
    Head { x: h.cols.album; width: h.cols.albumW; visible: h.cols.albumW > 0; label: "Album"; k: "album" }
    Head { x: h.cols.added; width: h.cols.addedW; visible: h.cols.addedW > 0; label: "Date added"; k: "added" }
    Item {
        x: h.cols.end + 30; width: 46; height: h.height
        Icon { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; name: "clock"; size: 14
            color: h.key === "duration" ? Theme.accent : clockHit.containsMouse ? Theme.fg : Theme.muted }
        MouseArea { id: clockHit; anchors.fill: parent; hoverEnabled: true; cursorShape: h.sortable ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: h.pick("duration") }
    }
    Rule { anchors.bottom: parent.bottom; x: 16; width: parent.width - 32 }

    component Head: Item {
        id: c
        property string label
        property string k
        property bool center: false
        readonly property bool on: h.key === k && k !== "order"
        height: h.height
        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.horizontalCenter: c.center ? parent.horizontalCenter : undefined
            spacing: 4
            T { text: c.label; font.pixelSize: 12; color: c.on ? Theme.accent : ch.containsMouse ? Theme.fg : Theme.muted }
            Icon { visible: c.on; anchors.verticalCenter: parent.verticalCenter; name: h.up ? "caret-up" : "caret-down"; size: 11; color: Theme.accent }
        }
        MouseArea { id: ch; anchors.fill: parent; hoverEnabled: true; cursorShape: h.sortable && c.k !== "order" ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (c.k !== "order") h.pick(c.k) }
    }
}
