import QtQuick
import qs

// One settings page: a heading, a line about it, and its groups below; scrolls when it is longer than the window.
Flickable {
    id: p
    property string title
    property string hint: ""
    property int wide: 760              // the widest the page gets
    property bool live: false           // SKETCH: whether the controls already change the system
    default property alias content: groups.data
    property alias corner: corner.data   // a button at the top right
    property Item keyHome: null         // what gets the keyboard while nothing else needs it
    contentHeight: all.height + 48
    interactive: false
    clip: true
    WheelScroll { view: p; step: 80 }
    Column {
        id: all
        x: 28; y: 22; width: Math.min(p.wide, p.width - 56)
        spacing: 22
        Item {
            width: parent.width; height: 48
            T { height: 28; text: p.title; font.pixelSize: 20; font.weight: Font.Medium }
            T { y: 28; height: 20; width: parent.width - (corner.width ? corner.width + 12 : 0); elide: Text.ElideRight; text: p.hint; color: Theme.muted; font.pixelSize: 12 }
            T { visible: !p.live; anchors.right: parent.right; height: 28; text: "Preview"; color: Theme.muted; font.pixelSize: 11 }
            Row { id: corner; anchors.right: parent.right; y: 6; spacing: 8 }
        }
        Column { id: groups; width: parent.width; spacing: 22 }
    }
    Rectangle {         // where the page is, when it scrolls
        visible: p.contentHeight > p.height
        parent: p; anchors.right: parent.right; anchors.rightMargin: 4; width: 3
        height: Math.max(30, p.height * p.height / p.contentHeight); y: (p.height - height) * p.contentY / Math.max(1, p.contentHeight - p.height)
        color: Theme.line
    }
}
