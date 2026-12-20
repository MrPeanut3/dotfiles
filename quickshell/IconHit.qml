import QtQuick

// A bare icon you can click: a soft square tint on hover, `on` = accent with a dot under it (shuffle,
// repeat, the side panels). `filled` swaps to the icon's filled form (`<name>-fill`).
Item {
    id: b
    property string icon: ""
    property bool filled: false
    property bool on: false
    property bool dot: on
    property color tint: on ? Theme.accent : hit.containsMouse ? Theme.fg : Theme.muted
    property int size: 16
    property int box: 28
    property string tip: ""
    signal clicked()
    width: box; height: box
    Pill { anchors.fill: parent; hot: hit.containsMouse }
    Icon { anchors.centerIn: parent; name: b.filled ? b.icon + "-fill" : b.icon; size: b.size; color: b.tint
        scale: hit.pressed ? 0.88 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } } }
    Rectangle { visible: b.dot; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 1; width: 4; height: 4; color: Theme.accent }
    MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    Tip { target: b; text: b.tip; show: hit.containsMouse }
}
