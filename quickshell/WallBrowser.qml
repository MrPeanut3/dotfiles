import QtQuick

// Search, tag and colour filters over a grid of wallpapers. The quick access menu and the Studio's library are both this.
Item {
    id: root
    property bool quickOnly: false          // only the wallpapers marked for quick access
    property string kind: ""                // "wallpaper", "fractal", "garden" or "" (all)
    readonly property bool tagless: kind === "fractal" || kind === "garden"      // all of one sort: no tags or tag filters there
    onKindChanged: if (tagless) tagSet = []                 // a hidden filter must not keep hiding things
    property bool marking: false            // cards have a quick access toggle, and there is an "In quick access" filter
    property bool onlyMarked: false
    property string current: ""             // what the monitor shows now
    property string selected: ""            // path
    property var tagSet: []
    property var colourSet: []
    readonly property var shown: Library.filter(search.text, tagSet, colourSet, quickOnly || onlyMarked, kind)
    readonly property var selectedItem: Library.find(selected)
    signal activated(string path)           // double click or Enter
    signal dismissed()

    readonly property int cols: Math.max(1, Math.floor(grid.width / 232))

    function focusSearch() { search.forceActiveFocus(); }
    function flip(list, value) { return list.indexOf(value) >= 0 ? list.filter(v => v !== value) : list.concat([value]); }
    function index() { return shown.findIndex(i => i.path === selected); }
    function step(by) {
        if (!shown.length) return;
        const i = index();
        selected = shown[i < 0 ? 0 : Math.max(0, Math.min(shown.length - 1, i + by))].path;
        grid.positionViewAtIndex(index(), GridView.Contain);
    }
    // something is always picked while there is something to pick
    onShownChanged: if (shown.length && index() < 0) selected = shown.some(i => i.path === current) ? current : shown[0].path

    Rectangle {
        id: box
        x: 8; y: 4; width: 240; height: 30
        color: Theme.raised; border.width: 1; border.color: search.activeFocus ? Theme.accent : Theme.line
        TextInput {
            id: search
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter; clip: true
            color: Theme.fg; selectionColor: Theme.accent; font.family: Theme.font; font.pixelSize: 13; selectByMouse: true
            Keys.onPressed: e => {
                const empty = search.text === "";
                if (e.key === Qt.Key_Escape) { if (empty) root.dismissed(); else search.text = ""; }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (root.selectedItem && root.index() >= 0) root.activated(root.selected); }
                else if (e.key === Qt.Key_Down) root.step(root.cols);
                else if (e.key === Qt.Key_Up) root.step(-root.cols);
                else if (e.key === Qt.Key_Right && (empty || search.cursorPosition === search.text.length)) root.step(1);
                else if (e.key === Qt.Key_Left && (empty || search.cursorPosition === 0)) root.step(-1);
                else return;
                e.accepted = true;
            }
        }
        T { x: 10; height: parent.height; visible: search.text === ""; text: "Search by name"; color: Theme.muted; font.pixelSize: 13 }
    }
    Flow {
        id: filters
        x: 260; y: 4; width: parent.width - x - 8; spacing: 6
        Repeater {
            model: root.tagless ? [] : Library.tags
            Btn { required property var modelData; text: modelData[1]; on: root.tagSet.indexOf(modelData[0]) >= 0; onClicked: root.tagSet = root.flip(root.tagSet, modelData[0]) }
        }
        Btn { visible: root.marking; text: "In quick access"; on: root.onlyMarked; onClicked: root.onlyMarked = !root.onlyMarked }
        Item { width: 8; height: 30 }
        Repeater {
            model: Library.colours
            Item {
                id: sw
                required property var modelData
                readonly property bool on: root.colourSet.indexOf(modelData[0]) >= 0
                width: 22; height: 30
                Rectangle { anchors.centerIn: parent; width: sw.on ? 22 : 16; height: width; color: sw.modelData[1]; border.width: sw.on ? 2 : 0; border.color: Theme.fg }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.colourSet = root.flip(root.colourSet, sw.modelData[0]) }
            }
        }
    }

    GridView {
        id: grid
        x: 0; y: Math.max(box.height, filters.height) + 12
        width: parent.width; height: parent.height - y
        cellWidth: Math.floor(width / root.cols); cellHeight: Math.round((cellWidth - 16) * 9 / 16) + 40
        model: root.shown
        interactive: false
        clip: true
        WheelScroll { id: wheel; view: grid; step: grid.cellHeight }
        delegate: Item {
            id: card
            required property var modelData
            readonly property bool on: modelData.path === root.selected
            width: grid.cellWidth; height: grid.cellHeight
            Item {
                id: pic
                x: 8; y: 4; width: parent.width - 16; height: Math.round(width * 9 / 16)
                Rectangle { anchors.fill: parent; anchors.margins: -3; color: "transparent"; border.width: 2; border.color: Theme.accent; visible: card.on }
                Rectangle { anchors.fill: parent; color: Theme.raised }
                Image { anchors.fill: parent; source: "file://" + card.modelData.thumb + "?" + card.modelData.stamp; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 480 }
                MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.selected = card.modelData.path; root.focusSearch(); }
                    onDoubleClicked: { root.selected = card.modelData.path; root.activated(card.modelData.path); } }
                Row {
                    x: 6; y: 6; spacing: 4
                    Repeater {
                        model: card.modelData.kind !== "wallpaper" ? [] : card.modelData.tags.filter(t => t !== "normal")
                        Rectangle { required property string modelData; width: label.implicitWidth + 12; height: 20; color: Theme.surface; border.width: 1; border.color: Theme.line
                            T { id: label; anchors.centerIn: parent; text: parent.modelData.toUpperCase(); font.pixelSize: 10 } }
                    }
                }
                // quick access toggle: always shown when marked, else on hover
                Btn {
                    visible: root.marking && (card.modelData.quick || m.containsMouse || hovering)
                    property bool hovering: false
                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 4
                    h: 24; text: card.modelData.quick ? "In quick" : "+ Quick"; on: card.modelData.quick
                    onClicked: Library.setQuick(card.modelData.path, !card.modelData.quick)
                    HoverHandler { onHoveredChanged: parent.hovering = hovered }
                }
            }
            T { x: 8; y: pic.y + pic.height + 6; width: pic.width; height: 20; elide: Text.ElideRight; font.pixelSize: 12
                text: (card.modelData.path === root.current ? "● " : "") + card.modelData.name; color: card.on ? Theme.fg : Theme.muted }
        }
    }
    Rectangle {
        visible: grid.contentHeight > grid.height
        x: parent.width - 4; y: grid.y + (grid.height - height) * (grid.contentY - grid.originY) / Math.max(1, grid.contentHeight - grid.height)
        width: 3; color: Theme.line
        height: Math.max(24, grid.height * grid.height / Math.max(1, grid.contentHeight))
    }
}
