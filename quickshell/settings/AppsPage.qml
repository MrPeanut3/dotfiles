import QtQuick
import Quickshell
import qs

// Which app opens what, and what starts with the desktop.
Page {
    id: page
    title: "Applications"
    hint: "Default and startup applications"
    readonly property var apps: DesktopEntries.applications.values.filter(a => !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name))
    function kind(cat, always) {
        const l = apps.filter(a => a.categories.indexOf(cat) >= 0).map(a => [a.id, a.name]);
        return l.some(a => a[0] === always[0]) ? l : [always].concat(l);
    }
    readonly property var startup: Prefs.get("startup", [])

    Group {
        title: "Default applications"
        Line { title: "Web browser"; Choice { key: "browser"; start: "firefox"; options: page.kind("WebBrowser", ["firefox", "Firefox"]) } Keycaps { keys: ["Super", "B"] } }
        Line { title: "Terminal"; Choice { key: "terminal"; start: "kitty"; options: page.kind("TerminalEmulator", ["kitty", "kitty"]) } Keycaps { keys: ["Super", "Q"] } }
        Line { title: "File manager"; Choice { key: "files"; start: "org.gnome.Nautilus"; options: page.kind("FileManager", ["org.gnome.Nautilus", "Files"]) } Keycaps { keys: ["Super", "E"] } }
    }
    Group {
        title: "Startup applications"
        Line { visible: page.startup.length === 0; title: "No startup applications" }
        Repeater {
            model: page.startup
            Line { required property var modelData; title: modelData[1]; Btn { icon: "trash"; onClicked: Prefs.set("startup", page.startup.filter(a => a[0] !== modelData[0])) } }
        }
    }
    Btn { icon: "plus"; text: "Add application"; onClicked: Prefs.show(add) }

    Component {
        id: add
        Sheet {
            id: a
            title: "Add startup application"
            function begin() { find.take(); }
            function put(app) { if (!page.startup.some(s => s[0] === app.id)) Prefs.set("startup", page.startup.concat([[app.id, app.name]])); Prefs.hide(); }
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
