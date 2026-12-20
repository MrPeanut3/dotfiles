import QtQuick
import Quickshell.Bluetooth
import qs

// Known and nearby Bluetooth devices.
Page {
    id: page
    title: "Bluetooth"
    hint: "Paired devices and pairing"
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property bool on: !!Prefs.get("bluetooth", !!bt && bt.enabled)
    readonly property var known: bt ? bt.devices.values.filter(d => d.paired).sort((a, b) => b.connected - a.connected || a.name.localeCompare(b.name)) : []

    Group {
        Line { icon: page.on ? "bluetooth" : "bluetooth-slash"; title: "Bluetooth"; strong: true; off: !page.bt
            hint: !page.bt ? "No adapter found" : page.on ? "On" : "Off"
            Toggle { key: "bluetooth"; start: !!page.bt && page.bt.enabled } }
    }
    Group {
        title: "Paired devices"
        visible: page.on
        Line { visible: page.known.length === 0; title: "No paired devices" }
        Repeater {
            model: page.known
            Line {
                required property var modelData
                icon: "bluetooth"; title: modelData.name
                hint: (modelData.connected ? "Connected" : "Not connected") + (modelData.batteryAvailable ? " · Battery " + Math.round(modelData.battery * 100) + " %" : "")
                Btn { text: "Forget"; onClicked: Prefs.show(forget, { name: modelData.name }) }
                Btn { text: modelData.connected ? "Disconnect" : "Connect"; on: !modelData.connected }
            }
        }
    }
    Btn { visible: page.on; icon: "plus"; text: "Pair new device"; onClicked: Prefs.show(pair) }

    Component {
        id: pair
        Sheet { title: "Pair new device"; hint: "Put the device in pairing mode to make it discoverable."
            T { height: 60; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Searching…"; color: Theme.muted }
            buttons: Btn { text: "Cancel"; onClicked: Prefs.hide() } }
    }
    Component {
        id: forget
        Sheet { property string name; title: "Forget " + name + "?"; hint: "The device will need to be paired again before use."
            buttons: [ Btn { text: "Cancel"; onClicked: Prefs.hide() }, Btn { text: "Forget"; on: true; onClicked: Prefs.hide() } ] }
    }
}
