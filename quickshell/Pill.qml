import QtQuick

// The square highlight behind a row, cell or button: accent when `on`, a soft tint while `hot` (hovered
// or picked with the keyboard), nothing otherwise. Colour changes fade.
Rectangle {
    property bool on: false
    property bool hot: false
    radius: Theme.radiusSm
    color: on ? Theme.accent : hot ? Theme.hover : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.fast } }
}
