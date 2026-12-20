import QtQuick
import Quickshell.Wayland
import qs

// Every shortcut; click one to press new keys for it.
Page {
    id: page
    title: "Keybinds"
    hint: "Select a shortcut to reassign it"
    readonly property var all: [].concat(...Shortcuts.groups.map(g => g[1]))
    function keysOf(b) { return Prefs.get("bind:" + b[1], b[0]); }
    function same(a, b) { return a.join("+").toLowerCase() === b.join("+").toLowerCase(); }

    Field { id: search; width: parent.width; icon: "magnifying-glass"; hint: "Search shortcuts" }
    Repeater {
        model: Shortcuts.groups
        Group {
            id: g
            required property var modelData
            readonly property var found: modelData[1].filter(b => (b[1] + " " + page.keysOf(b).join(" ")).toLowerCase().indexOf(search.text.trim().toLowerCase()) >= 0)
            title: modelData[0]
            visible: found.length > 0
            Repeater {
                model: g.found
                Line {
                    required property var modelData
                    height: 44
                    title: modelData[1]
                    clickable: true
                    onClicked: Prefs.show(press, { bind: modelData })
                    Keycaps { keys: page.keysOf(modelData) }
                }
            }
        }
    }
    Btn { icon: "plus"; text: "Add shortcut"; onClicked: Prefs.show(press, { bind: null }) }

    Component {
        id: press
        Sheet {
            id: p
            property var bind: null
            property var keys: []
            readonly property var taken: keys.length ? page.all.find(b => (!bind || b[1] !== bind[1]) && page.same(page.keysOf(b), keys)) || null : null
            title: bind ? bind[1] : "Add shortcut"
            hint: "Press the new key combination, or Escape to cancel."
            function begin() { catcher.forceActiveFocus(); }
            // while this is open the desktop's own shortcuts are switched off, so they can be pressed here
            ShortcutInhibitor { window: p.QsWindow?.window ?? null; enabled: true }
            Rectangle {
                id: catcher
                width: parent.width; height: 84
                color: Theme.raised; border.width: 1; border.color: activeFocus ? Theme.accent : Theme.line
                Keycaps { anchors.centerIn: parent; keys: p.keys.length ? p.keys : p.bind ? page.keysOf(p.bind) : []; opacity: p.keys.length ? 1 : 0.4 }
                T { anchors.centerIn: parent; visible: !p.keys.length && !p.bind; text: "Waiting for input…"; color: Theme.muted }
                readonly property var named: ({ [Qt.Key_Space]: "Space", [Qt.Key_Tab]: "Tab", [Qt.Key_Backtab]: "Tab", [Qt.Key_Return]: "Enter", [Qt.Key_Backspace]: "Backspace", [Qt.Key_Delete]: "Delete",
                    [Qt.Key_Left]: "Left", [Qt.Key_Right]: "Right", [Qt.Key_Up]: "Up", [Qt.Key_Down]: "Down", [Qt.Key_Print]: "Print", [Qt.Key_Home]: "Home", [Qt.Key_End]: "End" })
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape && !e.modifiers) return;
                    e.accepted = true;
                    if ([Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_AltGr].indexOf(e.key) >= 0) return;
                    const k = [];
                    if (e.modifiers & Qt.MetaModifier) k.push("Super");
                    if (e.modifiers & Qt.ControlModifier) k.push("Ctrl");
                    if (e.modifiers & Qt.AltModifier) k.push("Alt");
                    if (e.modifiers & Qt.ShiftModifier) k.push("Shift");
                    const f = e.key >= Qt.Key_F1 && e.key <= Qt.Key_F24 ? "F" + (e.key - Qt.Key_F1 + 1) : "";
                    const name = named[e.key] || f || (e.key > 32 && e.key < 0x250 ? String.fromCharCode(e.key) : "");
                    if (name) p.keys = k.concat([name]);
                }
            }
            Row { visible: !!p.taken; spacing: 8
                Icon { name: "warning"; size: 16 }
                T { height: 16; text: p.taken ? "Already assigned to: " + p.taken[1] : ""; font.pixelSize: 12 } }
            buttons: [ Btn { text: "Cancel"; onClicked: Prefs.hide() },
                       Btn { text: "Save"; on: p.keys.length > 0 && !p.taken; onClicked: { if (!on) return; if (p.bind) Prefs.set("bind:" + p.bind[1], p.keys); Prefs.hide(); } } ]
        }
    }
}
