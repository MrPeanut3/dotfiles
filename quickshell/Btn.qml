import QtQuick

// A small rounded button: an icon, a word, or both. Tints on hover, dips when pressed.
Item {
    id: b
    property string icon: ""
    property string text: ""
    property bool on: false
    property int h: 30
    signal clicked()
    implicitWidth: !text ? h + 2 : row.implicitWidth + 22
    implicitHeight: h
    Pill { anchors.centerIn: parent; width: parent.width; height: b.h; hot: bm.containsMouse; on: b.on
        scale: bm.pressed ? 0.93 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } } }
    Row {
        id: row
        anchors.centerIn: parent; spacing: 6
        Icon { visible: b.icon !== ""; anchors.verticalCenter: parent.verticalCenter; name: b.icon; size: 16; color: b.on ? Theme.accentFg : Theme.fg }
        T { visible: b.text !== ""; anchors.verticalCenter: parent.verticalCenter; text: b.text; font.pixelSize: 12; font.weight: Font.Medium
            color: b.on ? Theme.accentFg : Theme.fg }
    }
    MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
