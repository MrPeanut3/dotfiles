import QtQuick
import qs

// Settings that belong together: a small heading and a card of lines.
Column {
    id: g
    property string title: ""
    default property alias lines: inner.data
    width: parent ? parent.width : 0
    spacing: 8
    T { visible: g.title !== ""; height: 18; text: g.title; font.pixelSize: 12; font.weight: Font.Medium; color: Theme.muted }
    Rectangle {
        width: parent.width; height: inner.height; color: Theme.raised
        Column { id: inner; width: parent.width }
    }
}
