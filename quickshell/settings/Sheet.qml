import QtQuick
import qs

// What a popup holds: a title, a line of explanation, anything, and its buttons at the bottom right. Open it with Prefs.show(component).
Column {
    id: s
    property string title
    property string hint: ""
    property int wide: 400
    default property alias content: body.data
    property alias buttons: foot.data
    width: parent ? parent.width : wide
    spacing: 14
    T { width: parent.width; text: s.title; font.pixelSize: 16; font.weight: Font.Medium; elide: Text.ElideRight }
    T { visible: s.hint !== ""; width: parent.width; text: s.hint; color: Theme.muted; wrapMode: Text.WordWrap }
    Column { id: body; width: parent.width; spacing: 10; visible: children.length > 0 }
    Row { id: foot; anchors.right: parent.right; spacing: 8 }
}
