import QtQuick
import qs

// Optional features, off until someone wants them. A new one is one entry in `extras`; `options` are its own settings, shown in its popup.
Page {
    id: page
    title: "Extras"
    hint: "Optional features, disabled by default"
    // SKETCH: examples of what could go here; none of them is in this branch
    readonly property var extras: [
        { id: "discord", name: "Discord shortcut", icon: "command", about: "Open Discord with Super+D", options: [] },
        { id: "loginpad", name: "Login screen numpad", icon: "keyboard", about: "Enable numpad input on the login screen", root: true, options: [] },
        { id: "stealth", name: "Stealth mode", icon: "moon-stars", about: "Turns off displays and lighting while applications keep running", root: true,
          options: [["Turn off displays", true], ["Turn off keyboard lighting", true], ["Mute audio", true]] }
    ]
    function flip(e) { if (!Prefs.get("extra:" + e.id, false) && e.root) Prefs.show(install, { extra: e }); else Prefs.set("extra:" + e.id, !Prefs.get("extra:" + e.id, false)); }

    Group {
        title: "Optional features"
        Repeater {
            model: page.extras
            Line {
                id: line
                required property var modelData
                readonly property bool on: !!Prefs.get("extra:" + modelData.id, false)
                icon: modelData.icon; title: modelData.name; strong: true; hint: modelData.about
                Btn { visible: line.on && line.modelData.options.length > 0; icon: "gear"; text: "Configure"; onClicked: Prefs.show(setup, { extra: line.modelData }) }
                Toggle { on: line.on; onToggled: page.flip(line.modelData) }
            }
        }
    }

    Component {
        id: install
        Sheet {
            property var extra
            title: "Enable " + extra.name + "?"
            hint: "This feature requires administrator permission. Disabling it reverts all changes."
            buttons: [ Btn { text: "Cancel"; onClicked: Prefs.hide() }, Btn { text: "Enable"; on: true; onClicked: { Prefs.set("extra:" + extra.id, true); Prefs.hide(); } } ]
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
