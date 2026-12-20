import QtQuick
import Quickshell
import qs

// Every popup and dropdown of the Settings window, drawn inside it. A popup dims the page and sits in the middle; a dropdown hangs from
// the box it belongs to (also from one in a popup). Escape or a click outside closes the topmost.
Item {
    id: layer
    signal closed()
    readonly property color solid: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 1)
    property Item shown: null
    property var placed: null

    Connections {
        target: Prefs
        function onPopupChanged() {
            if (layer.shown) { layer.shown.destroy(); layer.shown = null; }
            if (!Prefs.popup) { layer.closed(); return; }
            layer.shown = Prefs.popup.component.createObject(slot, Prefs.popup.props);
            card.forceActiveFocus();
            if (layer.shown.begin) layer.shown.begin();
            pop.restart();
        }
        function onMenuChanged() {
            if (Prefs.menu) {
                if (Prefs.menu === layer.placed) return;
                layer.placed = Prefs.menu;
                list.place();
                if (Prefs.menu.keeper) Prefs.menu.keeper.forceActiveFocus(); else if (drop.search) find.take(); else list.forceActiveFocus();
                return;
            }
            layer.placed = null;
            if (Prefs.popup) card.forceActiveFocus(); else layer.closed();
        }
    }

    // ---- popup ----
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.55)
        opacity: Prefs.popup ? 1 : 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: Prefs.hide(); onWheel: e => e.accepted = true }
    }
    Panel {
        id: card
        visible: !!layer.shown
        anchors.centerIn: parent
        inset: 18
        color: layer.solid
        width: slot.width + edge; height: slot.height + edge
        Keys.onEscapePressed: Prefs.hide()
        MouseArea { anchors.fill: parent; anchors.margins: -card.inset }
        Item { id: slot; width: layer.shown ? Math.min(layer.shown.wide, layer.width - 80) : 0; height: layer.shown ? layer.shown.height : 0 }
        ParallelAnimation {
            id: pop
            NumberAnimation { target: card; property: "scale"; from: 0.94; to: 1; duration: Theme.med; easing.type: Easing.OutBack }
            NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: Theme.fast }
        }
    }

    // ---- dropdown ----
    // Prefs.menu: { anchor, options, current, picked(value) } and, if wanted, search (a field to find in a long list), ticked(value) (tick
    // boxes: the list stays open), keeper (an item that keeps the keyboard meanwhile).
    // options: [[value, text, { heading, image }], ...]; a heading can't be picked.
    MouseArea { anchors.fill: parent; visible: !!Prefs.menu; onClicked: Prefs.menu = null; onWheel: e => e.accepted = true }
    Panel {
        id: drop
        visible: !!Prefs.menu
        inset: 4
        color: layer.solid
        property real room: 0               // the most it can be tall where it hangs
        property real under: -1             // its bottom edge when it hangs above its box
        height: Math.min(room, Math.max(1, list.options.length) * 34 + edge + list.y)
        y: under >= 0 ? under - height : over
        property real over: 0
        readonly property bool search: !!Prefs.menu && !!Prefs.menu.search
        Field { id: find; visible: drop.search; width: parent.width; icon: "magnifying-glass"; hint: "Search"; onAccepted: list.take(list.currentIndex); onTextChanged: list.first()
            Keys.onEscapePressed: Prefs.menu = null
            Keys.onUpPressed: list.step(-1)
            Keys.onDownPressed: list.step(1) }
        ListView {
            id: list
            readonly property var all: Prefs.menu ? Prefs.menu.options : []
            readonly property var options: {
                const q = drop.search ? find.text.trim().toLowerCase() : "";
                return q ? all.filter(o => !(o[2] && o[2].heading) && o[1].toLowerCase().indexOf(q) >= 0) : all;
            }
            y: drop.search ? 40 : 0; width: parent.width; height: parent.height - y
            clip: true; interactive: false
            WheelScroll { view: list }
            model: options
            function head(i) { return !!(options[i] && options[i][2] && options[i][2].heading); }
            function first() { currentIndex = 0; if (head(0)) step(1); }
            function step(d) { let i = currentIndex + d; while (i >= 0 && i < options.length && head(i)) i += d; if (i >= 0 && i < options.length) currentIndex = i; }
            function place() {
                find.text = ""; resting = null;
                const a = Prefs.menu.anchor, at = a.mapToItem(layer, 0, 0);
                const below = layer.height - at.y - a.height - 12, above = at.y - 12;
                const want = options.length * 34 + drop.edge + y, up = below < Math.min(want, 180) && above > below;
                drop.width = Math.max(a.width, drop.search ? 260 : 160);
                drop.room = Math.min(360, up ? above : below);
                drop.x = Math.max(8, Math.min(layer.width - drop.width - 8, drop.width > a.width ? at.x : at.x + a.width - drop.width));
                drop.under = up ? at.y - 4 : -1;
                drop.over = at.y + a.height + 4;
                const now = options.findIndex(o => o[0] === Prefs.menu.current);
                if (now >= 0) currentIndex = now; else first();
                positionViewAtIndex(currentIndex, ListView.Contain);
            }
            // a list that opens under a resting mouse also hears a "move": only a pointer that is somewhere else than then counts
            property var resting: null
            function moved(at) { if (!resting) { resting = at; return false; } return at.x !== resting.x || at.y !== resting.y; }
            function take(i) {
                const m = Prefs.menu;
                if (!m || !options[i] || head(i)) return;
                const value = options[i][0];
                if (m.ticked && m.ticked(value) !== undefined) { m.picked(value); return; }
                Prefs.menu = null; m.picked(value);
            }
            Keys.onEscapePressed: Prefs.menu = null
            Keys.onUpPressed: step(-1)
            Keys.onDownPressed: step(1)
            Keys.onReturnPressed: take(currentIndex)
            Keys.onEnterPressed: take(currentIndex)
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property var more: modelData[2] || {}
                readonly property var tick: Prefs.menu && Prefs.menu.ticked ? Prefs.menu.ticked(modelData[0]) : undefined
                width: list.width; height: 34
                Pill { visible: !row.more.heading; anchors.fill: parent; hot: list.currentIndex === row.index }
                Image { id: pic; visible: source != ""; x: 9; y: 8; width: 18; height: 18; sourceSize: Qt.size(18, 18); source: row.more.image ? Quickshell.iconPath(row.more.image, true) : "" }
                Icon { visible: row.more.image !== undefined && pic.source == ""; x: 10; y: 9; size: 16; name: "app-window"; color: Theme.muted }
                T { x: row.more.image !== undefined ? 36 : 10; width: parent.width - x - 30; height: 34; elide: Text.ElideRight; text: row.modelData[1]
                    color: row.more.heading ? Theme.muted : Theme.fg; font.pixelSize: row.more.heading ? 11 : 13; font.weight: row.more.heading ? Font.Medium : Font.Normal }
                Rectangle { visible: row.tick !== undefined; anchors.right: parent.right; anchors.rightMargin: 8; y: 9; width: 16; height: 16; color: row.tick ? Theme.accent : "transparent"; border.width: 1; border.color: row.tick ? Theme.accent : Theme.muted
                    Icon { visible: !!row.tick; anchors.centerIn: parent; name: "check"; size: 11; color: Theme.accentFg } }
                Icon { visible: row.tick === undefined && !row.more.heading && !!Prefs.menu && Prefs.menu.current === row.modelData[0]; anchors.right: parent.right; anchors.rightMargin: 10; y: 10; name: "check"; size: 14; color: Theme.accent }
                MouseArea { enabled: !row.more.heading; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onPositionChanged: e => { if (list.moved(mapToItem(layer, e.x, e.y))) list.currentIndex = row.index; } onClicked: list.take(row.index) }
            }
            T { visible: list.count === 0; x: 10; height: 34; text: "No results"; color: Theme.muted }
        }
    }
}
