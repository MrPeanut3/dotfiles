import QtQuick
import qs

// Optional features, off until someone wants them. A new one is one entry in `extras`; `options` are its own settings, shown in its popup.
Page {
    id: page
    title: "Extras"
    hint: "Optional features, disabled by default"
    error: Config.error
    readonly property var stealth: Config.next("stealth")
    readonly property string pad: pads.out.trim()           // on, off, or none: not this login screen
    Read { id: pads; command: [Config.bin + "hc-loginpad", "status"] }
    Connections { target: Config; function onDone() { pads.running = true; } }

    readonly property var extras: [
        { id: "loginpad", name: "Login screen numpad", icon: "keyboard", on: Config.wanted("loginpad", pad === "on"), off: pad === "none" || pad === "", options: [],
          about: pad === "none" ? "Requires the login screen included with this desktop" : "The number pad always types numbers on the login screen. Requires administrator permission",
          set: v => Config.want("extras", "loginpad", v, pad === "on") },
        { id: "stealth", name: "Stealth mode", icon: "moon-stars", on: stealth.on, off: false, about: "Turns off displays and lighting while applications keep running",
          options: [["dark", "Turn off displays"], ["lights", "Turn off keyboard lighting"], ["mute", "Mute audio"], ["lock", "Lock the screen"]], set: v => Config.set("stealth", { on: v }) }
    ]

    Group {
        title: "Optional features"
        Repeater {
            model: page.extras
            Line {
                id: line
                required property var modelData
                icon: modelData.icon; title: modelData.name; strong: true; hint: modelData.about; off: modelData.off
                Btn { visible: line.modelData.on && line.modelData.options.length > 0; icon: "gear"; text: "Configure"; onClicked: Prefs.show(setup) }
                Toggle { on: line.modelData.on; onToggled: line.modelData.set(!on) }
            }
        }
    }

    Component {
        id: setup
        Sheet {
            id: s
            readonly property var extra: page.extras.find(e => e.id === "stealth")
            title: extra.name
            hint: "Start it from the power menu or with a shortcut (Keybinds, Shell). Any key or mouse movement ends it."
            Group { Repeater { model: s.extra.options; Line { id: o; required property var modelData; height: 46; title: modelData[1]
                Toggle { on: page.stealth[o.modelData[0]]; onToggled: { const v = {}; v[o.modelData[0]] = !on; Config.set("stealth", v); } } } } }
            buttons: Btn { text: "Done"; on: true; onClicked: Prefs.hide() }
        }
    }
}
