import QtQuick

// A colour: drag in the square (saturation across, brightness down), pick the hue on the strip under it, or type it.
Column {
    id: root
    property color value: "#3aa0ff"
    signal picked(string colour)            // while dragging too
    spacing: 6

    property real h: 0.58
    property real s: 0.77
    property real v: 1
    property string own: ""                 // the last colour this picker made: not to be read back (greys would lose their hue)
    readonly property color shown: Qt.hsva(h, s, v, 1)
    function hex(c) { const f = n => ("0" + Math.round(n * 255).toString(16)).slice(-2); return "#" + f(c.r) + f(c.g) + f(c.b); }
    // `value` is only ever read: assigning it here would destroy the caller's binding
    function take() { own = hex(Qt.hsva(h, s, v, 1)); picked(own); }
    function load(c) { if (c.hsvHue >= 0) h = c.hsvHue; s = c.hsvSaturation; v = c.hsvValue; }
    onValueChanged: if (hex(value) !== own) { own = ""; load(value); }
    Component.onCompleted: load(value)
    function clamp(n) { return Math.max(0, Math.min(1, n)); }

    Rectangle {
        width: root.width; height: 130; color: Qt.hsva(root.h, 1, 1, 1)
        Rectangle { anchors.fill: parent; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#ffffffff" } GradientStop { position: 1; color: "#00ffffff" } } }
        Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: 1; color: "#ff000000" } } }
        Rectangle { x: root.s * parent.width - 6; y: (1 - root.v) * parent.height - 6; width: 12; height: 12; color: "transparent"; border.width: 2; border.color: root.v > 0.6 && root.s < 0.5 ? "#000000" : "#ffffff" }
        MouseArea {
            anchors.fill: parent; preventStealing: true; cursorShape: Qt.CrossCursor
            function at(e) { root.s = root.clamp(e.x / width); root.v = root.clamp(1 - e.y / height); root.take(); }
            onPressed: e => at(e)
            onPositionChanged: e => { if (pressed) at(e); }
        }
    }
    Item {
        width: root.width; height: 18
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#ff0000" } GradientStop { position: 0.167; color: "#ffff00" } GradientStop { position: 0.333; color: "#00ff00" }
                GradientStop { position: 0.5; color: "#00ffff" } GradientStop { position: 0.667; color: "#0000ff" } GradientStop { position: 0.833; color: "#ff00ff" } GradientStop { position: 1; color: "#ff0000" }
            }
        }
        Rectangle { x: root.h * (parent.width - width); width: 6; height: parent.height; color: "transparent"; border.width: 2; border.color: Theme.fg }
        MouseArea {
            anchors.fill: parent; preventStealing: true
            function at(e) { root.h = Math.min(0.999, root.clamp(e.x / width)); root.take(); }
            onPressed: e => at(e)
            onPositionChanged: e => { if (pressed) at(e); }
        }
    }
    Row {
        spacing: 6
        Rectangle { width: 28; height: 28; color: root.shown; border.width: 1; border.color: Theme.line }
        Rectangle {
            width: 100; height: 28; color: Theme.raised; border.width: 1; border.color: field.activeFocus ? Theme.accent : Theme.line
            TextInput {
                id: field
                anchors.fill: parent; anchors.margins: 6; verticalAlignment: TextInput.AlignVCenter; maximumLength: 7; selectByMouse: true
                color: Theme.fg; selectionColor: Theme.accent; font.pixelSize: 13
                text: root.hex(root.shown)
                function use() { const t = (text.charAt(0) === "#" ? text : "#" + text).toLowerCase(); if (/^#[0-9a-f]{6}$/.test(t)) { root.load(Qt.darker(t, 1)); root.own = t; root.picked(t); } }
                onTextEdited: if (text.length === 7 || (text.length === 6 && text.charAt(0) !== "#")) use()
                onAccepted: use()
            }
        }
    }
}
