import QtQuick
import qs

// Optional features, off until someone wants them. A new one is one entry in `extras`; `options` are its own settings, shown in its popup.
Page {
    id: page
    title: "Extras"
    hint: "Optional features. Off until you switch them on"
    // SKETCH: examples of what could go here; none of them is in this branch
    readonly property var extras: [
        { id: "discord", name: "Discord shortcut", icon: "command", about: "Super+D opens Discord", options: [] },
        { id: "loginpad", name: "Numpad at login", icon: "keyboard", about: "Type your password on the numpad", root: true, options: [] },
        { id: "stealth", name: "Stealth mode", icon: "moon-stars", about: "The PC looks asleep but keeps working", root: true,
          options: [["Screens go dark", true], ["Keyboard lights go out", true], ["Sound off", true]] }
    ]
    function flip(e) { if (!Prefs.get("extra:" + e.id, false) && e.root) Prefs.show(install, { extra: e }); else Prefs.set("extra:" + e.id, !Prefs.get("extra:" + e.id, false)); }

    Group {
        title: "Examples"
        Repeater {
            model: page.extras
            Line {
                id: line
                required property var modelData
                readonly property bool on: !!Prefs.get("extra:" + modelData.id, false)
                icon: modelData.icon; title: modelData.name; strong: true; hint: modelData.about
                Btn { visible: line.on && line.modelData.options.length > 0; icon: "gear"; text: "Set up"; onClicked: Prefs.show(setup, { extra: line.modelData }) }
                Toggle { on: line.on; onToggled: page.flip(line.modelData) }
            }
        }
    }

    Component {
        id: install
        Sheet {
            property var extra
            title: "Switch on " + extra.name + "?"
            hint: "It changes the system, so it asks for your password. Switching it off undoes it."
            buttons: [ Btn { text: "Cancel"; onClicked: Prefs.hide() }, Btn { text: "Switch on"; on: true; onClicked: { Prefs.set("extra:" + extra.id, true); Prefs.hide(); } } ]
        }
    }
    Component {
        id: setup
        Sheet {
            id: s
            property var extra
            title: extra.name
            Group { Repeater { model: s.extra.options; Line { required property var modelData; height: 46; title: modelData[0]; Toggle { key: s.extra.id + ":" + modelData[0]; start: modelData[1] } } } }
            buttons: Btn { text: "Done"; on: true; onClicked: Prefs.hide() }
        }
    }
}
