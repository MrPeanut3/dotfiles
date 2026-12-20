import QtQuick

// The Music window's one pop-up menu (right click, ⋯ buttons, sort pickers). open(items, x, y) with
// items like { text, icon, checked, action: fn, items: [...] (a submenu, opened in place), line: true }.
// A click outside, Esc or picking a row closes it.
Item {
    id: root
    property var items: []
    property var trail: []             // parent menus, for Back
    property real px: 0
    property real py: 0
    readonly property bool shown: items.length > 0
    visible: shown || box.opacity > 0

    function open(list, x, y) { root.trail = []; root.items = list; root.px = x; root.py = y; }
    function close() { root.items = []; root.trail = []; }
    function enter(item) { root.trail = root.trail.concat([root.items]); root.items = item.items; }
    function back() { const t = root.trail.slice(); root.items = t.pop(); root.trail = t; }

    MouseArea {
        anchors.fill: parent
        enabled: root.shown
        acceptedButtons: Qt.AllButtons
        onPressed: root.close()
        onWheel: root.close()
    }
    Panel {
        id: box
        inset: 4
        width: 240
        height: Math.min(col.implicitHeight + edge, root.height - 16)
        x: Math.max(8, Math.min(root.px, root.width - width - 8))
        y: root.py + height + 8 > root.height ? Math.max(8, root.py - height) : root.py
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.97)
        opacity: root.shown ? 1 : 0
        scale: root.shown ? 1 : 0.94
        transformOrigin: Item.TopLeft
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }    // clicks on the menu's own gaps stay here
        Flickable {
            anchors.fill: parent
            contentHeight: col.implicitHeight
            clip: true
            interactive: contentHeight > height
            Column {
                id: col
                width: parent.width
                MenuRow { visible: root.trail.length > 0; text: "Back"; icon: "caret-left"; onPicked: root.back() }
                Repeater {
                    model: root.items
                    Item {
                        id: entry
                        required property var modelData
                        width: col.width
                        height: modelData.line ? 9 : 32
                        Rule { visible: !!entry.modelData.line; anchors.centerIn: parent; width: parent.width - 12 }
                        MenuRow {
                            visible: !entry.modelData.line
                            anchors.fill: parent
                            text: entry.modelData.text || ""
                            icon: entry.modelData.icon || ""
                            checked: !!entry.modelData.checked
                            more: !!entry.modelData.items
                            dim: !!entry.modelData.disabled
                            onPicked: {
                                const it = entry.modelData;
                                if (it.disabled) return;
                                if (it.items) { root.enter(it); return; }
                                root.close();
                                if (it.action) it.action();
                            }
                        }
                    }
                }
            }
        }
    }

    component MenuRow: Item {
        id: r
        property string text
        property string icon
        property bool checked
        property bool more
        property bool dim
        signal picked()
        width: col.width; height: 32
        Pill { anchors.fill: parent; hot: rm.containsMouse && !r.dim }
        Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; visible: r.icon !== ""; name: r.icon; size: 15; color: r.dim ? Theme.muted : Theme.fg }
        T { x: r.icon !== "" ? 34 : 12; width: parent.width - x - 30; height: parent.height; text: r.text; elide: Text.ElideRight; font.pixelSize: 13
            color: r.dim ? Theme.muted : r.checked ? Theme.accent : Theme.fg }
        Icon { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
            visible: r.checked || r.more; name: r.more ? "caret-right" : "check"; size: 14; color: r.checked ? Theme.accent : Theme.muted }
        MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: r.dim ? Qt.ArrowCursor : Qt.PointingHandCursor; onClicked: r.picked() }
    }
}
