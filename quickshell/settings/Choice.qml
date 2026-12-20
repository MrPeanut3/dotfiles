import QtQuick
import qs

// A dropdown: the picked option, and the list inside the window (PopupLayer). options: [[value, text], ...]. `key` as in Toggle.
Rectangle {
    id: c
    property string key: ""
    property var start
    property var options: []
    property bool search: false         // a field to find one in a long list
    property var value: key ? Prefs.get(key, start) : start
    signal picked(var value)
    readonly property var found: options.find(o => o[0] === value)
    readonly property bool open: !!Prefs.menu && Prefs.menu.anchor === c
    width: 210; height: 32
    color: m.containsMouse || open ? Theme.hover : Theme.raised
    border.width: 1; border.color: open ? Theme.accent : Theme.line
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    T { x: 10; width: parent.width - 38; height: parent.height; elide: Text.ElideRight; text: c.found ? c.found[1] : String(c.value ?? ""); font.pixelSize: 12 }
    Icon { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; name: "caret-down"; size: 12
        rotation: c.open ? 180 : 0; Behavior on rotation { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: Prefs.menu = { anchor: c, options: c.options, current: c.value, search: c.search, picked: v => { if (v === c.value) return; if (c.key) Prefs.set(c.key, v); c.picked(v); } } }
}
