import QtQuick

// A Phosphor icon (icons/, bold weight), drawn in any colour; colour changes fade.
Image {
    id: i
    property string name: ""
    property color color: Theme.fg
    property int size: 18
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    width: size; height: size
    sourceSize: Qt.size(size, size)
    smooth: true
    source: !name || !Icons.body[name] ? "" : "data:image/svg+xml;utf8," + encodeURIComponent(
        '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256" fill="' + i.color + '">'
        + Icons.body[name] + '</svg>')
}
