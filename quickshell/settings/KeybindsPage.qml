import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs

// Shortcuts: a keyboard that shows them, and all of them in a list to search, change and add to. While this page is open the desktop's own
// shortcuts are off and every key goes to the drawn keyboard.
Page {
    id: page
    title: "Keybinds"
    hint: "System shortcuts are suspended while this page is open"
    live: true
    keyHome: board
    wide: 1000
    corner: [
        Choice { visible: !bar.editing; width: 150; height: 30; start: board.size; options: [["100", "Full size (100 %)"], ["80", "Tenkeyless (80 %)"], ["75", "Compact (75 %)"], ["60", "Compact (60 %)"]]; onPicked: v => Shortcuts.setBoard({ size: v }) },
        Choice { visible: !bar.editing; width: 76; height: 30; start: board.form; options: [["ansi", "ANSI"], ["iso", "ISO"]]; onPicked: v => Shortcuts.setBoard({ form: v }) },
        Btn { visible: !bar.editing; icon: "plus"; text: "Add shortcut"; on: true; onClicked: { if (!board.key) board.clear(); bar.start(null); page.contentY = 0; page.refocus(); } }
    ]
    function refocus() { if (!Prefs.menu) board.forceActiveFocus(); }
    Component.onCompleted: Shortcuts.look()

    ShortcutInhibitor { window: page.QsWindow.window; enabled: page.visible }

    Process {               // what is printed on the keys, for the layout in use
        running: true
        command: ["sh", "-c", "o() { hyprctl getoption input:kb_$1 -j | jq -r '.str // \"\"'; }; exec python3 \"$0\" \"$(o layout)\" \"$(o variant)\" \"$(o options)\" \"$(o model)\"", Quickshell.shellPath("data/keymap.py")]
        stdout: StdioCollector { onStreamFinished: { try { board.names = JSON.parse(text); } catch (e) { console.warn("keymap:", e); } } }
    }

    // ---------------- making one ----------------
    ShortcutBar { id: bar; width: parent.width; board: board; onFinished: { board.clear(); page.refocus(); } }

    // ---------------- the keyboard ----------------
    Board {
        id: board
        width: parent.width
        focus: true
        size: ["100", "80", "75", "60"].indexOf(Shortcuts.user.board.size) >= 0 ? Shortcuts.user.board.size : "100"
        form: Shortcuts.user.board.form === "iso" ? "iso" : "ansi"
        readonly property var hit: key ? Shortcuts.holder(combo, "") : null
        Keys.onPressed: e => { e.accepted = true; if (!e.isAutoRepeat) board.take(e.nativeScanCode); }
        Keys.onReleased: e => { e.accepted = true; if (!e.isAutoRepeat) board.letGo(e.nativeScanCode); }
        onActiveFocusChanged: if (!activeFocus) drop()

        // the strip: what the picked keys do
        Row {
            anchors.verticalCenter: parent.verticalCenter; spacing: 12
            Keycaps { anchors.verticalCenter: parent.verticalCenter; small: true; visible: board.combo !== ""; keys: Shortcuts.caps(board.combo) }
            T { anchors.verticalCenter: parent.verticalCenter; font.weight: board.hit ? Font.Medium : Font.Normal; color: board.hit ? Theme.fg : Theme.muted
                text: board.hit ? board.hit.name : board.key ? "Not assigned" : board.mods.length ? page.found.length + (page.found.length === 1 ? " shortcut" : " shortcuts") : "Press or click keys to see their shortcut" }
        }
        Row {
            visible: !bar.editing && board.key !== ""
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 4
            Btn { visible: !board.hit; h: 28; icon: "plus"; text: "Assign"; onClicked: bar.start(null) }
            Btn { visible: !!board.hit && !board.hit.outside; h: 28; icon: "pencil-simple"; text: "Edit"; onClicked: bar.start(board.hit) }
        }
    }

    // ---------------- search and filters ----------------
    property string group: "All"
    readonly property var groupNames: ["All"].concat(["Applications", "Windows", "Desktop", "Shell", "Media", "Other"].filter(g => Shortcuts.entries.some(e => e.group === g)))
    readonly property string status: Prefs.get("keys:status", "all")
    readonly property string device: Prefs.get("keys:device", "all")
    readonly property string sort: Prefs.get("keys:sort", "group")
    readonly property bool filtered: search.text.trim() !== "" || group !== "All" || status !== "all" || device !== "all" || !bar.editing && board.combo !== ""
    function clearFilters() { search.text = ""; group = "All"; Prefs.set("keys:status", "all"); Prefs.set("keys:device", "all"); board.clear(); }

    // everything but the category, so each category can show how many it has
    readonly property var matching: {
        // "volume", "super d" or "super+d": every word has to be found, a single letter only as a key
        const words = search.text.toLowerCase().split(/[\s+]+/).filter(w => w), mods = bar.editing ? [] : board.mods, key = bar.editing ? "" : board.key.toLowerCase();
        return Shortcuts.entries.filter(e => {
            const p = Shortcuts.parse(e.keys), caps = Shortcuts.caps(e.keys).map(c => c.toLowerCase());
            if (key ? p.key.toLowerCase() !== key || p.mods.length !== mods.length : false) return false;
            if (!mods.every(m => p.mods.indexOf(m) >= 0)) return false;
            if (status === "on" && !e.on || status === "off" && e.on || status === "custom" && !(e.own || e.changed || e.outside)) return false;
            const k = p.key.toLowerCase(), dev = k.indexOf("mouse") === 0 ? "mouse" : k.indexOf("xf86") === 0 ? "media" : "keyboard";
            if (device !== "all" && dev !== device) return false;
            const text = (e.name + " " + e.group + " " + e.kind + " " + (e.do ? e.do.join(" ") : "")).toLowerCase();
            return words.every(w => caps.indexOf(w) >= 0 || w.length > 1 && (text.indexOf(w) >= 0 || caps.some(c => c.indexOf(w) === 0)));
        });
    }
    readonly property var found: {
        const l = matching.filter(e => group === "All" || e.group === group);
        const by = { name: (a, b) => a.name.localeCompare(b.name), keys: (a, b) => Shortcuts.caps(a.keys).join("+").localeCompare(Shortcuts.caps(b.keys).join("+")) }[sort];
        return by ? l.sort(by) : l;
    }
    readonly property var sections: sort !== "group" ? [["", found]] : groupNames.slice(1).map(g => [g, found.filter(e => e.group === g)]).filter(s => s[1].length)

    Column {
        width: parent.width; spacing: 10
        Row {
            id: tools
            width: parent.width; spacing: 8
            readonly property int box: width < 620 ? 112 : 140
            Field { id: search; width: parent.width - 3 * (tools.box + 8); icon: "magnifying-glass"; hint: "Search by name, action or keys"; Keys.onEscapePressed: { text = ""; page.refocus(); } }
            Choice { width: tools.box; height: 36; key: "keys:status"; start: "all"; options: [["all", "All states"], ["on", "Enabled"], ["off", "Disabled"], ["custom", "Customised"]] }
            Choice { width: tools.box; height: 36; key: "keys:device"; start: "all"; options: [["all", "All devices"], ["keyboard", "Keyboard"], ["mouse", "Mouse"], ["media", "Media keys"]] }
            Choice { width: tools.box; height: 36; key: "keys:sort"; start: "group"; options: [["group", "By category"], ["name", "By name"], ["keys", "By keys"]] }
        }
        Flow {
            width: parent.width; spacing: 4
            Repeater {
                model: page.groupNames
                Btn { required property string modelData; h: 28; on: page.group === modelData; onClicked: page.group = modelData
                    text: modelData + "  " + (modelData === "All" ? page.matching.length : page.matching.filter(e => e.group === modelData).length) }
            }
            Btn { visible: page.filtered; h: 28; icon: "x"; text: board.combo && !bar.editing ? Shortcuts.caps(board.combo).join(" + ") : "Clear filters"; onClicked: page.clearFilters() }
        }
    }
    Row { visible: Shortcuts.error !== ""; spacing: 8; Icon { name: "warning"; size: 16 } T { height: 16; width: page.width - 100; elide: Text.ElideRight; text: Shortcuts.error; font.pixelSize: 12 } }

    // ---------------- the list ----------------
    Group { visible: Shortcuts.ready && page.found.length === 0; Line { title: "No shortcuts found"; hint: board.key && !bar.editing ? Shortcuts.caps(board.combo).join(" + ") + " is not assigned" : "Try other words or clear the filters"; Btn { text: "Clear filters"; onClicked: page.clearFilters() } } }
    Repeater {
        model: page.sections
        Group {
            id: sec
            required property var modelData
            title: modelData[0]
            Repeater {
                model: sec.modelData[1]
                Line {
                    id: line
                    required property var modelData
                    readonly property var e: modelData
                    height: 46
                    title: e.name
                    hint: e.outside ? "Defined in local.lua" : e.own ? e.kind : e.changed ? "Modified" : ""
                    Keycaps { opacity: line.e.on ? 1 : 0.4; keys: Shortcuts.caps(line.e.keys) }
                    Item {          // always the same width, so the keys stand in one column
                        width: 142; height: 30
                        Row {
                            visible: !line.e.outside
                            anchors.right: parent.right; spacing: 2
                            Btn { icon: "arrow-clockwise"; visible: line.e.changed; opacity: line.hovered ? 1 : 0.4; onClicked: Shortcuts.reset(line.e.id) }
                            Btn { icon: "trash"; visible: line.e.own; opacity: line.hovered ? 1 : 0.4; onClicked: Prefs.show(removal, { entry: line.e }) }
                            Btn { icon: "pencil-simple"; opacity: line.hovered ? 1 : 0.4; onClicked: { bar.start(line.e); page.contentY = 0; page.refocus(); } }
                            Item { width: 6; height: 1 }
                            Toggle { anchors.verticalCenter: parent.verticalCenter; on: line.e.on; onToggled: Shortcuts.setOn(line.e.id, !line.e.on) }
                        }
                    }
                }
            }
        }
    }
    Btn { visible: Object.keys(Shortcuts.user.changed).length + Shortcuts.user.added.length > 0; icon: "arrow-clockwise"; text: "Restore defaults"; onClicked: Prefs.show(restore) }

    Component {
        id: removal
        Sheet { property var entry; title: "Remove this shortcut?"; hint: Shortcuts.caps(entry.keys).join(" + ") + " will no longer be assigned to “" + entry.name + "”."
            buttons: [ Btn { text: "Cancel"; onClicked: Prefs.hide() }, Btn { text: "Remove"; on: true; onClicked: { Shortcuts.remove(entry.id); Prefs.hide(); } } ] }
    }
    Component {
        id: restore
        Sheet { title: "Restore default shortcuts?"; hint: "All modified shortcuts are reset and all custom shortcuts are removed."
            buttons: [ Btn { text: "Cancel"; onClicked: Prefs.hide() }, Btn { text: "Restore"; on: true; onClicked: { Shortcuts.resetAll(); Prefs.hide(); } } ] }
    }
}
