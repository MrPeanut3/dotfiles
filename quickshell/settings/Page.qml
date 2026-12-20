import QtQuick
import qs

// One settings page: a heading, a line about it, and its groups below; scrolls when it is longer than the window.
Flickable {
    id: p
    property string title
    property string hint: ""
    property bool live: false           // SKETCH: whether the controls already change the system
    default property alias content: groups.data
    contentHeight: all.height + 48
    interactive: false
    clip: true
    WheelScroll { view: p; step: 80 }
    Column {
        id: all
        x: 28; y: 22; width: Math.min(760, p.width - 56)
        spacing: 22
        Item {
            width: parent.width; height: 48
            T { height: 28; text: p.title; font.pixelSize: 20; font.weight: Font.Medium }
            T { y: 28; height: 20; width: parent.width; elide: Text.ElideRight; text: p.hint; color: Theme.muted; font.pixelSize: 12 }
            T { anchors.right: parent.right; height: 28; text: p.live ? "Works already" : "Sketch: changes nothing yet"; color: Theme.muted; font.pixelSize: 11 }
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
