import QtQuick
import Quickshell

// A tray app's own menu (left click on its icon), drawn like the shell's other menus.
// Submenus slide in from the right in place, with a Back row on top; going back slides the other way.
Column {
    id: root
    property int maxHeight: 600
    property var stack: []      // submenu entries we went into, innermost last
    property int dir: 1         // which way the last change went, for the slide
    readonly property var item: Shell.trayItem
    readonly property var current: stack.length ? stack[stack.length - 1] : (item ? item.menu : null)
    readonly property int row: 34
    spacing: 2

    Connections { target: Shell; function onTrayItemChanged() { root.stack = []; } }
    QsMenuOpener { id: opener; menu: root.current }
    onCurrentChanged: { slide.from = 24 * root.dir; slide.restart(); fade.restart(); }
    function into(e) { root.dir = 1; root.stack = root.stack.concat([e]); }
    function back() { root.dir = -1; root.stack = root.stack.slice(0, -1); }

    // header: the app's name, or the submenu's (with a back arrow)
    Item {
        width: root.width; height: 38
        Pill { anchors.fill: parent; hot: back.containsMouse && root.stack.length > 0 }
        Row {
            x: 10; height: parent.height; spacing: 6
            Icon { visible: root.stack.length > 0; name: "caret-left"; size: 16; anchors.verticalCenter: parent.verticalCenter }
            T {
                height: parent.height; width: root.width - 50; elide: Text.ElideRight
                font.pixelSize: 14; font.weight: Font.Medium
                text: root.stack.length ? root.stack[root.stack.length - 1].text.replace(/_(?!_)/g, "").replace(/__/g, "_")
                    : root.item ? (root.item.title || root.item.tooltipTitle || root.item.id) : ""
            }
        }
        MouseArea { id: back; anchors.fill: parent; enabled: root.stack.length > 0; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: root.back() }
    }
    Flickable {
        id: flick
        width: root.width
        height: Math.min(list.height, root.maxHeight)
        contentHeight: list.height
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Column {
            id: list
            width: root.width
            NumberAnimation on x { id: slide; to: 0; duration: Theme.med; easing.type: Easing.OutCubic; running: false }
            NumberAnimation on opacity { id: fade; from: 0; to: 1; duration: Theme.med; running: false }
            Repeater {
                model: opener.children
                Item {
                    id: e
                    required property var modelData
                    readonly property bool hot: hover.containsMouse && modelData.enabled
                    readonly property bool box: modelData.buttonType !== QsMenuButtonType.None
                    readonly property bool radio: modelData.buttonType === QsMenuButtonType.RadioButton
                    readonly property bool checked: modelData.checkState === Qt.Checked
                    width: list.width
                    height: modelData.isSeparator ? 9 : root.row
                    Rule { visible: e.modelData.isSeparator; x: 10; y: 4; width: parent.width - 20 }
                    Pill { anchors.fill: parent; visible: !e.modelData.isSeparator; hot: e.hot }
                    // checkbox / radio: rounded square or circle, filled with the accent when on
                    Rectangle {
                        visible: e.box && !e.modelData.isSeparator
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        width: 14; height: 14; radius: e.radio ? 7 : 0
                        color: e.checked ? Theme.accent : "transparent"
                        border.width: 1.5; border.color: e.checked ? Theme.accent : Theme.muted
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                        Icon { anchors.centerIn: parent; visible: e.checked && !e.radio; name: "check"; size: 10; color: Theme.accentFg }
                        Rectangle { anchors.centerIn: parent; visible: e.checked && e.radio; width: 6; height: 6; radius: 3; color: Theme.accentFg }
                    }
                    T {
                        visible: !e.modelData.isSeparator
                        x: 12 + (e.box ? 24 : 0); height: parent.height
                        width: parent.width - x - 34; elide: Text.ElideRight
                        text: e.modelData.text.replace(/_(?!_)/g, "").replace(/__/g, "_")
                        color: !e.modelData.enabled ? Theme.muted : Theme.fg
                    }
                    Icon {
                        visible: e.modelData.hasChildren && !e.modelData.isSeparator
                        name: "caret-right"; size: 14
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        color: Theme.muted
                    }
                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !e.modelData.isSeparator
                        cursorShape: e.modelData.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (!e.modelData.enabled) return;
                            if (e.modelData.hasChildren) { root.into(e.modelData); return; }
                            e.modelData.triggered();
                            Shell.close();
                        }
                    }
                }
            }
        }
    }
}
