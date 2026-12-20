import QtQuick
import qs

// One setting: what it is on the left, its control on the right. `clickable` makes the whole line a button.
Item {
    id: l
    property string title
    property string hint: ""
    property string icon: ""
    property bool strong: false
    property bool clickable: false
    readonly property bool hovered: over.hovered
    property bool off: false            // greyed out: something above it is switched off
    default property alias control: slot.data
    signal clicked()
    width: parent ? parent.width : 0
    height: 54
    enabled: !off
    opacity: off ? 0.4 : 1
    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    HoverHandler { id: over }
    Rule { visible: l.y > 0; x: 14; width: parent.width - 28 }
    Pill { anchors.fill: parent; hot: m.containsMouse }
    MouseArea { id: m; enabled: l.clickable; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: l.clicked() }
    Icon { id: ic; visible: l.icon !== ""; x: 14; anchors.verticalCenter: parent.verticalCenter; name: l.icon; size: 18 }
    Column {
        x: l.icon ? 44 : 14; width: l.width - x - slot.width - 28; anchors.verticalCenter: parent.verticalCenter; spacing: 2
        T { width: parent.width; elide: Text.ElideRight; text: l.title; font.weight: l.strong ? Font.Medium : Font.Normal }
        T { visible: l.hint !== ""; width: parent.width; elide: Text.ElideRight; text: l.hint; font.pixelSize: 11; color: Theme.muted }
    }
    Row { id: slot; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
        onChildrenChanged: { for (const c of children) c.anchors.verticalCenter = slot.verticalCenter; } }
}
