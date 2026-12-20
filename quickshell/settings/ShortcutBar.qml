import QtQuick
import Quickshell
import qs

// A shortcut being made, as one box read from left to right: keys | action | what exactly. Each part opens a list; once one is picked the
// next opens by itself. The keys can be picked in the list, on the drawn keyboard, or pressed.
Column {
    id: bar
    property Item board                 // the drawn keyboard: its picked combination is this shortcut's
    property bool editing: false
    property string id_: ""             // the shortcut being changed, "" = a new one
    property string kind: ""
    property string what: ""
    readonly property string keys: board.key ? board.combo : ""
    readonly property var act: Shortcuts.action(kind)
    readonly property var taken: keys ? Shortcuts.holder(keys, id_) : null
    readonly property bool done: keys !== "" && kind !== "" && what.trim() !== ""
    signal finished()

    function start(entry) {
        id_ = entry ? entry.id : ""; kind = entry && entry.do ? entry.do[0] : ""; what = entry && entry.do ? entry.do[1] : "";
        command.text = kind === "command" ? what : "";
        if (entry) board.show(entry.keys);
        editing = true;
        if (board.key && !kind) next();
    }
    function stop() { editing = false; Prefs.menu = null; finished(); }
    function save() { if (!done) return; Shortcuts.save(id_, keys, [kind, what.trim()]); stop(); }
    function next() {                   // open the first part that is still empty
        if (!editing || Prefs.menu) return;
        if (!kind) Qt.callLater(second.open); else if (!what) third.begin();
    }
    Connections { target: bar.board; function onChosen() { if (bar.editing && !(Prefs.menu && Prefs.menu.keeper)) bar.next(); } }

    readonly property var keyList: {
        const k = [["", "Modifiers", { heading: true }]].concat(Shortcuts.modNames.map(m => ["mod:" + m, Shortcuts.caps(m)[0]]));
        const add = (title, list) => { k.push(["", title, { heading: true }]); for (const n of list) k.push([n, Shortcuts.caps(n)[0]]); };
        add("Letters and numbers", "abcdefghijklmnopqrstuvwxyz0123456789".split(""));
        add("Other keys", ["space", "Return", "Tab", "BackSpace", "Escape", "Print", "Delete", "Insert", "Home", "End", "Page_Up", "Page_Down", "Left", "Right", "Up", "Down",
            "grave", "minus", "equal", "bracketleft", "bracketright", "backslash", "semicolon", "apostrophe", "comma", "period", "slash"]);
        add("Function keys", [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12].map(n => "F" + n));
        add("Number pad", [90, 87, 88, 89, 83, 84, 85, 79, 80, 81, 91, 106, 63, 82, 86, 104].map(c => "code:" + c));
        add("Mouse", ["mouse:272", "mouse:273", "mouse:274", "mouse:275", "mouse:276", "mouse_up", "mouse_down", "mouse_left", "mouse_right"]);
        add("Media keys", ["XF86AudioRaiseVolume", "XF86AudioLowerVolume", "XF86AudioMute", "XF86AudioMicMute", "XF86AudioPlay", "XF86AudioNext", "XF86AudioPrev", "XF86MonBrightnessUp", "XF86MonBrightnessDown"]);
        return k;
    }
    function pickKey(v) {
        if (v.indexOf("mod:") === 0) { const m = v.slice(4); board.stale = false; board.mods = board.mods.indexOf(m) >= 0 ? board.mods.filter(x => x !== m) : board.mods.concat([m]); }
        else { board.key = v; next(); }
    }

    component Part: Item {
        id: part
        property string title
        property string shown: ""
        property string empty: ""
        property bool active: false
        property bool off: false
        property bool custom: false     // shows what is put in it instead of `shown`
        property bool caret: true
        default property alias extra: inner.data
        signal clicked()
        height: 52; enabled: !off; opacity: off ? 0.45 : 1
        Pill { anchors.fill: parent; hot: pm.containsMouse || part.active }
        Rectangle { visible: part.active; anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Theme.accent }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: part.clicked() }
        T { x: 12; y: 6; height: 14; text: part.title; font.pixelSize: 10; font.weight: Font.Medium; color: Theme.muted }
        T { visible: !part.custom; x: 12; y: 22; height: 22; width: parent.width - 34; elide: Text.ElideRight; text: part.shown || part.empty; color: part.shown ? Theme.fg : Theme.muted }
        Icon { anchors.right: parent.right; anchors.rightMargin: 10; y: 27; name: "caret-down"; size: 12; color: Theme.muted; visible: part.caret }
        Item { id: inner; x: 12; y: 21; width: parent.width - 34; height: 26; clip: true }
    }

    visible: height > 0
    height: editing ? box.height + (note.visible ? note.height + 8 : 0) : 0
    clip: true
    spacing: 8
    Behavior on height { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }

    Rectangle {
        id: box
        width: bar.width; height: 56
        color: Theme.raised; border.width: Theme.outlineW; border.color: Theme.outline
        Row {
            x: 2; y: 2
            readonly property real w: box.width - 4 - end.width
            id: parts
            Part {
                id: first
                width: parts.w * 0.34; title: "Shortcut"; custom: true; active: !bar.keys || (!!Prefs.menu && Prefs.menu.anchor === first)
                onClicked: Prefs.menu = { anchor: first, options: bar.keyList, current: bar.board.key, keeper: bar.board, ticked: v => v.indexOf("mod:") === 0 ? bar.board.mods.indexOf(v.slice(4)) >= 0 : undefined, picked: v => bar.pickKey(v) }
                Keycaps { visible: bar.board.combo !== ""; small: true; keys: Shortcuts.caps(bar.board.combo) }
                T { visible: bar.board.combo === ""; height: 24; text: "Press keys or select"; color: Theme.muted }
            }
            Rule { vertical: true; height: 52 }
            Part {
                id: second
                width: parts.w * 0.28; title: "Action"; shown: bar.act ? bar.act.name : ""; empty: "Select action"; active: !!bar.keys && !bar.kind
                function open() { Prefs.menu = { anchor: second, options: Shortcuts.base.actions.map(a => [a.kind, a.name]), current: bar.kind, picked: v => { if (v !== bar.kind) { bar.kind = v; bar.what = ""; command.text = ""; } Qt.callLater(third.begin); } }; }
                onClicked: open()
            }
            Rule { vertical: true; height: 52 }
            Part {
                id: third
                width: parts.w * 0.38 - 2; off: !bar.kind; custom: bar.kind === "command"; caret: !custom
                title: bar.kind === "app" ? "Application" : bar.kind === "command" ? "Command" : bar.act ? bar.act.name : "Options"
                shown: bar.what ? Shortcuts.nameOf([bar.kind, bar.what]) : ""; empty: bar.kind === "app" ? "Select application" : "Select"
                active: !!bar.keys && !!bar.kind && !bar.what
                readonly property var list: bar.kind === "app" ? DesktopEntries.applications.values.filter(a => !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name)).map(a => [a.id, a.name, { image: a.icon || "" }])
                    : bar.act && bar.act.options ? Object.keys(bar.act.options).map(k => [k, bar.act.options[k].name]) : []
                function begin() {
                    if (bar.kind === "command") { command.forceActiveFocus(); return; }
                    Prefs.menu = { anchor: third, options: list, current: bar.what, search: list.length > 10, picked: v => bar.what = v };
                }
                onClicked: begin()
                TextInput {
                    id: command
                    visible: bar.kind === "command"
                    width: parent.width; height: 24; verticalAlignment: TextInput.AlignVCenter; clip: true
                    font.family: Theme.mono; font.pixelSize: 12; color: Theme.fg; selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                    onTextEdited: bar.what = text
                    onAccepted: bar.save()
                    T { visible: !command.text; height: 24; text: "e.g. notify-send hello"; color: Theme.muted; font.family: Theme.mono; font.pixelSize: 12 }
                }
            }
        }
        Row {
            id: end
            anchors.right: parent.right; y: 2; height: 52; leftPadding: 10; rightPadding: 10; spacing: 6
            Btn { anchors.verticalCenter: parent.verticalCenter; text: "Cancel"; onClicked: bar.stop() }
            Btn { anchors.verticalCenter: parent.verticalCenter; text: bar.taken ? "Replace" : bar.id_ ? "Update" : "Add"; on: bar.done; opacity: bar.done ? 1 : 0.45; onClicked: bar.save() }
        }
    }
    Row {
        id: note
        visible: !!bar.taken
        spacing: 8
        Icon { name: "warning"; size: 16 }
        T { height: 16; font.pixelSize: 12; text: bar.taken ? Shortcuts.caps(bar.keys).join(" + ") + " is assigned to “" + bar.taken.name + "”. This replaces it." : "" }
    }
}
