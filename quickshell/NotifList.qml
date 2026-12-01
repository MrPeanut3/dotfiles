import QtQuick
import Quickshell

// The notification history: heading with the count and "Clear all", then the list (newest first,
// scrolls past maxHeight). New ones slide in, cleared ones slide away.
// Click runs the notification's default action and removes it; right click or × only removes it.
Column {
    id: root
    property int maxHeight: 360

    Item {
        width: root.width; height: 40
        Row {
            x: 10; height: 40; spacing: 8
            T { height: 40; text: "Notifications"; font.pixelSize: 14; font.weight: Font.Medium }
            Rectangle {
                visible: Notifs.count > 0
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(20, n.implicitWidth + 10); height: 20; radius: 0; color: Theme.accentSoft
            T { id: n; anchors.centerIn: parent; text: Notifs.count; font.pixelSize: 11; font.weight: Font.Medium }
            }
        }
        Btn { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "Clear all"; visible: Notifs.count > 0; onClicked: Notifs.clear() }
    }
    Item {
        visible: Notifs.count === 0
        width: root.width; height: 64
        Column {
            anchors.centerIn: parent; spacing: 4
            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: Shell.dnd ? "bell-slash" : "bell"; color: Theme.muted; size: 20 }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: "You're all caught up"; color: Theme.muted; font.pixelSize: 12 }
        }
    }
    ListView {
        id: list
        width: root.width
        height: Math.min(contentHeight, root.maxHeight)
        Behavior on height { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        spacing: 2
        model: ScriptModel { values: Notifs.list }
        delegate: Item {
            id: h
            required property var modelData
            width: list.width; height: 68
            HoverHandler { id: hov }
            Pill { anchors.fill: parent; hot: mouse.containsMouse }
            T { x: 10; y: 8; height: 16; text: h.modelData.n ? (h.modelData.n.appName || "Notification") : ""; font.pixelSize: 11; font.weight: Font.Medium; color: Theme.muted }
            T { anchors.right: parent.right; anchors.rightMargin: 10; y: 8; height: 16; font.pixelSize: 11; color: Theme.muted; text: Notifs.age(h.modelData.time)
                opacity: hov.hovered ? 0 : 1; Behavior on opacity { NumberAnimation { duration: Theme.fast } } }
            T { x: 10; y: 26; height: 18; width: parent.width - 20; elide: Text.ElideRight; font.weight: Font.Medium; text: h.modelData.n ? h.modelData.n.summary : "" }
            T { x: 10; y: 45; height: 16; width: parent.width - 20; elide: Text.ElideRight; font.pixelSize: 12; color: Theme.muted
                text: h.modelData.n ? h.modelData.n.body.replace(/\n/g, " ") : "" }
            MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: m => {
                    const def = h.modelData.n ? h.modelData.n.actions.find(a => a.identifier === "default") : null;
                    if (m.button === Qt.LeftButton && def) { def.invoke(); Shell.close(); }
                    Notifs.dismiss(h.modelData);
                } }
            Btn { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; h: 24; icon: "x"
                opacity: hov.hovered ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                onClicked: Notifs.dismiss(h.modelData) }
        }
        add: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.med }
            NumberAnimation { property: "x"; from: 30; to: 0; duration: Theme.med; easing.type: Easing.OutCubic }
        }
        remove: Transition {
            NumberAnimation { property: "opacity"; to: 0; duration: Theme.med }
            NumberAnimation { property: "x"; to: -40; duration: Theme.med; easing.type: Easing.InCubic }
        }
        displaced: Transition { NumberAnimation { property: "y"; duration: Theme.med; easing.type: Easing.OutCubic } }
    }
}
