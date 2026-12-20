import QtQuick

// A titled row of cards that fills the width: one row (or `rows`) until "Show all".
Column {
    id: shelf
    property string title
    property var items: []
    property var app
    property int rows: 1
    property bool all: false
    readonly property int cols: Math.max(2, Math.floor(width / 190))
    readonly property int limit: all ? items.length : cols * rows
    visible: items.length > 0
    spacing: 4

    Item {
        width: parent.width; height: 36
        T { x: 10; height: parent.height; text: shelf.title; font.pixelSize: 20; font.weight: Font.Medium }
        T {
            visible: shelf.items.length > shelf.cols * shelf.rows
            anchors.right: parent.right; anchors.rightMargin: 10; height: parent.height
            text: shelf.all ? "Show less" : "Show all"; font.pixelSize: 12; font.weight: Font.Medium
            color: more.containsMouse ? Theme.fg : Theme.muted; font.underline: more.containsMouse
            MouseArea { id: more; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: shelf.all = !shelf.all }
        }
    }
    Grid {
        columns: shelf.cols
        Repeater {
            model: shelf.items.slice(0, shelf.limit)
            MusicCard { width: Math.floor(shelf.width / shelf.cols); app: shelf.app }
        }
    }
}
