import QtQuick
import qs

// Every popup and dropdown of the Settings window, drawn inside it. A popup dims the page and sits in the middle; a dropdown hangs from
// the box it belongs to (also from one in a popup). Escape or a click outside closes the topmost.
Item {
    id: layer
    signal closed()
    readonly property color solid: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 1)
    property Item shown: null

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
            if (Prefs.menu) { list.place(); list.forceActiveFocus(); }
            else if (Prefs.popup) card.forceActiveFocus();
            else layer.closed();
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
    MouseArea { anchors.fill: parent; visible: !!Prefs.menu; onClicked: Prefs.menu = null; onWheel: e => e.accepted = true }
    Panel {
        id: drop
        visible: !!Prefs.menu
        inset: 4
        color: layer.solid
        ListView {
            id: list
            readonly property var options: Prefs.menu ? Prefs.menu.options : []
            width: parent.width; height: parent.height
            clip: true; interactive: false
            WheelScroll { view: list }
            model: options
            function place() {
                const a = Prefs.menu.anchor, at = a.mapToItem(layer, 0, 0);
                const below = layer.height - at.y - a.height - 12, above = at.y - 12;
                const want = options.length * 34 + drop.edge, up = below < Math.min(want, 180) && above > below;
                drop.width = Math.max(a.width, 160);
                drop.height = Math.min(want, 320, up ? above : below);
                drop.x = Math.max(8, Math.min(layer.width - drop.width - 8, at.x + a.width - drop.width));
                drop.y = up ? at.y - drop.height - 4 : at.y + a.height + 4;
                currentIndex = Math.max(0, options.findIndex(o => o[0] === Prefs.menu.current));
                positionViewAtIndex(currentIndex, ListView.Contain);
            }
            function take(i) { const m = Prefs.menu; if (!m || !options[i]) return; const value = options[i][0]; Prefs.menu = null; m.picked(value); }
            Keys.onEscapePressed: Prefs.menu = null
            Keys.onUpPressed: decrementCurrentIndex()
            Keys.onDownPressed: incrementCurrentIndex()
            Keys.onReturnPressed: take(currentIndex)
            Keys.onEnterPressed: take(currentIndex)
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                width: list.width; height: 34
                Pill { anchors.fill: parent; hot: list.currentIndex === row.index }
                T { x: 10; width: parent.width - 40; height: 34; elide: Text.ElideRight; text: row.modelData[1] }
                Icon { visible: Prefs.menu && Prefs.menu.current === row.modelData[0]; anchors.right: parent.right; anchors.rightMargin: 10; y: 10; name: "check"; size: 14; color: Theme.accent }
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onEntered: list.currentIndex = row.index; onClicked: list.take(row.index) }
            }
        }
    }
}
