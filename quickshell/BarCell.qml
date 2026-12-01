import QtQuick

// A status cell on the bar: icon and value on a rounded pill. Hover tints it, `opened` fills it with the
// accent, `badge` puts a small accent dot on the icon. `tip` shows under it after a moment's hover.
// With `doubles`, a single click waits a moment so a double click doesn't also count as one.
Item {
    id: c
    property string label: ""      // shown only when there's no icon
    property string icon: ""
    property string value: ""
    property string tip: ""
    property bool strong: false     // value in the normal colour; false = a little quieter
    property bool badge: false
    property bool opened: false
    property bool doubles: false
    signal clicked()
    signal doubleClicked()
    signal scrolled(int delta)
    implicitWidth: row.implicitWidth + 20
    height: Theme.bar
    Behavior on implicitWidth { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }

    Pill {
        id: pill
        anchors { fill: parent; topMargin: 4; bottomMargin: 4 }
        on: c.opened; hot: mouse.containsMouse
        scale: mouse.pressed ? 0.94 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        height: Theme.bar; spacing: 7
        scale: pill.scale
        Item {
            width: ic.width; height: ic.height; anchors.verticalCenter: parent.verticalCenter
            visible: c.icon !== ""
            Icon { id: ic; name: c.icon; color: c.opened ? Theme.accentFg : Theme.fg }
            Rectangle {
                width: 7; height: 7; radius: 0; x: ic.width - 5; y: -1
                color: c.opened ? Theme.accentFg : Theme.accent
                border.width: 1.5; border.color: c.opened ? Theme.accent : Theme.bg
                scale: c.badge ? 1 : 0
                Behavior on scale { NumberAnimation { duration: Theme.med; easing.type: Easing.OutBack } }
            }
        }
        T { visible: c.label !== "" && c.icon === ""; text: c.label; height: parent.height; font.pixelSize: 12; color: c.opened ? Theme.accentFg : Theme.muted }
        T { visible: c.value !== ""; text: c.value; height: parent.height; font.pixelSize: 13; font.weight: Font.Medium
            color: c.opened ? Theme.accentFg : c.strong ? Theme.fg : Qt.tint(Theme.fg, Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.15)) }
    }
    Timer { id: single; interval: 280; onTriggered: c.clicked() }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // no onDoubleClicked here, so both clicks of a double click arrive in onClicked
        onClicked: {
            if (!c.doubles) c.clicked();
            else if (single.running) { single.stop(); c.doubleClicked(); }
            else single.start();
        }
        onWheel: w => c.scrolled(w.angleDelta.y)
    }
    Tip { target: c; text: c.tip; show: mouse.containsMouse && !c.opened && !mouse.pressed }
}
