import QtQuick
import Quickshell
import Quickshell.Widgets

// One tray icon (drawn by the app). Left click opens its menu (TrayMenu, in the shared Menu window),
// right click activates the app (usually opens its window), middle click is the app's second action.
Item {
    id: t
    property var item
    property string screenName: ""
    readonly property bool opened: Shell.open === "tray" && Shell.trayItem === t.item && Shell.screenName === t.screenName
    width: 30; height: parent.height
    Pill { anchors { fill: parent; topMargin: 4; bottomMargin: 4 } on: t.opened; hot: mouse.containsMouse }
    IconImage {
        anchors.centerIn: parent
        implicitSize: 16
        source: t.item ? t.item.icon : ""
        scale: mouse.pressed ? 0.85 : mouse.containsMouse ? 1.1 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: m => {
            if (!t.item) return;
            const menuFirst = m.button === Qt.LeftButton;
            if (m.button === Qt.MiddleButton) t.item.secondaryActivate();
            else if (menuFirst && t.item.hasMenu) Shell.tray(t.item, t.screenName);
            else if (!t.item.onlyMenu) { Shell.close(); t.item.activate(); }
            else if (t.item.hasMenu) Shell.tray(t.item, t.screenName);
        }
    }
    Tip { target: t; text: t.item ? (t.item.tooltipTitle || t.item.title || t.item.id) : ""; show: mouse.containsMouse && !t.opened }
}
