import QtQuick
import Quickshell
import qs

// Which app opens what, and what starts with the desktop.
Page {
    id: page
    title: "Applications"
    hint: "Default and startup applications"
    error: Config.error
    readonly property var apps: DesktopEntries.applications.values.filter(a => !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name))
    function kind(cat, now) {
        const l = apps.filter(a => a.categories.indexOf(cat) >= 0).map(a => [a.id, a.name, { image: a.icon || "" }]), a = DesktopEntries.byId(now);
        return l.some(x => x[0] === now) ? l : [[now, a ? a.name : now, { image: a ? a.icon : "" }]].concat(l);
    }
    // what its shortcut opens: the application's own entry, or the one these dotfiles come with
    readonly property var usual: ({ browser: "firefox", terminal: "kitty", files: "org.gnome.Nautilus" })
    function now(what) { const e = Shortcuts.entries.find(x => x.id === "default." + what); return e && e.do && e.do[0] === "app" ? e.do[1] : usual[what]; }
    function pick(what, id) {
        Shortcuts.setDefault(what, id === usual[what] ? ["default", what] : ["app", id]);
        Config.want("apps", what, id, was[what]);
    }
    readonly property var was: { const o = {}; for (const w in usual) { const c = Shortcuts.saved.changed["default." + w]; o[w] = c && c.do && c.do[0] === "app" ? c.do[1] : usual[w]; } return o; }
    function caps(what) { const e = Shortcuts.entries.find(x => x.id === "default." + what); return e && e.on ? Shortcuts.caps(e.keys) : []; }
    readonly property var startup: Config.next("startup").apps
    function setStartup(list) { Config.set("startup", { apps: list }); }

    component Default: Line {
        id: def
        property string what
        property string cat
        hint: what === "terminal" ? "Themes are made for kitty" : ""
        Choice { start: page.now(def.what); options: page.kind(def.cat, page.now(def.what)); onPicked: v => page.pick(def.what, v) }
        Keycaps { keys: page.caps(def.what) }
    }
    Group {
        title: "Default applications"
        Default { title: "Web browser"; what: "browser"; cat: "WebBrowser" }
        Default { title: "Terminal"; what: "terminal"; cat: "TerminalEmulator" }
        Default { title: "File manager"; what: "files"; cat: "FileManager" }
    }
    Group {
        title: "Startup applications"
        Line { visible: page.startup.length === 0; title: "No startup applications" }
        Repeater {
            model: page.startup
            Line { id: one; required property string modelData; readonly property var app: DesktopEntries.byId(modelData); title: app ? app.name : modelData; hint: app ? "" : "Not installed"
                Btn { icon: "trash"; onClicked: page.setStartup(page.startup.filter(a => a !== one.modelData)) } }
        }
    }
    Btn { icon: "plus"; text: "Add application"; onClicked: Prefs.show(add) }

    Component {
        id: add
        Sheet {
            id: a
            title: "Add startup application"
            function begin() { find.take(); }
            function put(app) { if (page.startup.indexOf(app.id) < 0) page.setStartup(page.startup.concat([app.id])); Prefs.hide(); }
            Field { id: find; width: parent.width; icon: "magnifying-glass"; hint: "Search applications"; onAccepted: if (list.model.length) a.put(list.model[0]) }
            ListView {
                id: list
                width: parent.width; height: 280; clip: true; interactive: false
                WheelScroll { view: list }
                model: page.apps.filter(x => x.name.toLowerCase().indexOf(find.text.trim().toLowerCase()) >= 0)
                delegate: Item {
                    id: row
                    required property var modelData
                    width: list.width; height: 38
                    Pill { anchors.fill: parent; hot: am.containsMouse }
                    Image { id: pic; x: 8; y: 8; width: 22; height: 22; sourceSize: Qt.size(22, 22); source: Quickshell.iconPath(row.modelData.icon, true) }
                    Icon { visible: pic.source == ""; x: 9; y: 9; size: 20; name: "app-window" }
                    T { x: 40; width: parent.width - 48; height: 38; elide: Text.ElideRight; text: row.modelData.name }
                    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: a.put(row.modelData) }
                }
            }
            buttons: Btn { text: "Cancel"; onClicked: Prefs.hide() }
        }
    }
}
