import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import qs

// Known and nearby Bluetooth devices. On or off is a setting (Save); connecting and pairing are done at once.
Page {
    id: page
    title: "Bluetooth"
    hint: "Paired devices and pairing"
    error: Config.error
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property bool on: !!bt && bt.enabled
    readonly property bool wanted: Config.wanted("bluetooth", on)
    readonly property var all: bt ? bt.devices.values : []
    readonly property var known: all.filter(d => d.paired).sort((a, b) => b.connected - a.connected || a.name.localeCompare(b.name))
    // nearby ones that say what they are (the rest only have an address)
    readonly property var near: all.filter(d => !d.paired && d.deviceName).sort((a, b) => a.name.localeCompare(b.name))

    Group {
        Line { icon: page.on ? "bluetooth" : "bluetooth-slash"; title: "Bluetooth"; strong: true; off: !page.bt
            hint: !page.bt ? "No adapter found" : page.wanted !== page.on ? "Save to turn " + (page.wanted ? "on" : "off") : page.on ? "On" : "Off"
            Toggle { on: page.wanted; onToggled: Config.want("bluetooth", "bluetooth", !on, page.on) } }
    }
    Group {
        title: "Paired devices"
        visible: page.on
        Line { visible: page.known.length === 0; title: "No paired devices" }
        Repeater {
            model: ScriptModel { values: page.known }
            Line {
                id: dev
                required property var modelData
                readonly property bool moving: modelData.state === BluetoothDeviceState.Connecting || modelData.state === BluetoothDeviceState.Disconnecting
                icon: "bluetooth"; title: modelData.name
                hint: (modelData.state === BluetoothDeviceState.Connecting ? "Connecting…" : modelData.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…" : modelData.connected ? "Connected" : "Not connected")
                    + (modelData.batteryAvailable ? " · Battery " + Math.round(modelData.battery * 100) + " %" : "")
                Btn { text: "Forget"; onClicked: Prefs.show(forget, { dev: dev.modelData }) }
                Btn { text: dev.modelData.connected ? "Disconnect" : "Connect"; on: !dev.modelData.connected; opacity: dev.moving ? 0.45 : 1; onClicked: { if (dev.moving) return; if (dev.modelData.connected) dev.modelData.disconnect(); else dev.modelData.connect(); } }
            }
        }
    }
    Btn { visible: page.on; icon: "plus"; text: "Pair new device"; onClicked: Prefs.show(pair) }

    Component {
        id: pair
        Sheet {
            id: p
            property var dev: null          // the one being paired
            property string failed: ""
            property string code: ""        // the number both sides have to show
            property string type_: ""       // or the one to type on the device
            title: "Pair new device"; hint: failed || (code ? "Does " + name + " show this code?" : type_ ? "Type this code on " + name + ", then press Enter." : dev ? "Pairing with " + name + "…" : "Put the device in pairing mode to make it discoverable.")
            readonly property string name: dev ? dev.name : "the other device"
            // pairing needs someone to answer for this computer, and codes have to be shown: bluetoothctl does that part
            Process {
                id: agent
                running: true; stdinEnabled: true
                property string heard: ""
                command: ["stdbuf", "-o0", "bluetoothctl", "--agent", "KeyboardDisplay"]
                onStarted: write("default-agent\n")
                function answer(text) { write(text + "\n"); heard = ""; p.code = ""; }
                stdout: SplitParser {
                    splitMarker: ""
                    onRead: data => {
                        const t = (agent.heard + data).replace(/\x1b\[[0-9;]*[A-Za-z]|[\r\x01\x02]/g, "").slice(-400);
                        agent.heard = t;
                        let m;
                        if ((m = t.match(/Confirm passkey (\d+) \(yes\/no\):/))) { agent.heard = ""; p.code = m[1]; }
                        else if (/(Accept pairing|Authorize service [^\n]*) \(yes\/no\):/.test(t)) agent.answer(p.dev ? "yes" : "no");
                        else if ((m = t.match(/(?:Passkey|PIN code): (\w+)/))) p.type_ = m[1];
                    }
                }
            }
            Component.onCompleted: page.bt.discovering = true
            Component.onDestruction: { if (dev && dev.pairing) dev.cancelPair(); if (page.bt) page.bt.discovering = false; }
            function take(d) { if (dev) return; failed = ""; code = ""; type_ = ""; dev = d; d.pair(); }
            Connections {
                target: p.dev
                function onPairedChanged() { if (!p.dev.paired) return; p.dev.trusted = true; p.dev.connect(); p.dev = null; Prefs.hide(); }
                function onPairingChanged() { if (!p.dev.pairing && !p.dev.paired) late.restart(); }
            }
            Timer { id: late; interval: 400; onTriggered: if (p.dev && !p.dev.paired && !p.dev.pairing) { p.failed = "Could not pair with " + p.dev.name + ". Put it in pairing mode and try again."; p.code = ""; p.type_ = ""; p.dev = null; } }
            T { visible: text !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: p.code || p.type_; font.pixelSize: 28; font.weight: Font.Medium; font.letterSpacing: 4 }
            ListView {
                id: list
                visible: !p.code && !p.type_
                width: parent.width; height: Math.max(60, Math.min(240, count * 40)); clip: true; interactive: false
                WheelScroll { view: list }
                model: ScriptModel { values: page.near }
                delegate: Item {
                    id: row
                    required property var modelData
                    width: list.width; height: 40; opacity: p.dev && p.dev !== modelData ? 0.4 : 1
                    Pill { anchors.fill: parent; hot: rm.containsMouse }
                    Icon { x: 10; y: 11; size: 18; name: "bluetooth" }
                    T { x: 40; width: parent.width - 120; height: 40; elide: Text.ElideRight; text: row.modelData.name }
                    T { anchors.right: parent.right; anchors.rightMargin: 10; height: 40; text: p.dev === row.modelData ? "Pairing…" : "Pair"; font.pixelSize: 12; color: Theme.muted }
                    MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: p.take(row.modelData) }
                }
                T { visible: list.count === 0; height: 60; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Searching…"; color: Theme.muted }
            }
            buttons: [ Btn { text: "Cancel"; onClicked: { if (p.code) agent.answer("no"); Prefs.hide(); } }, Btn { visible: p.code !== ""; text: "Pair"; on: true; onClicked: agent.answer("yes") } ]
        }
    }
    Component {
        id: forget
        Sheet { id: f; property var dev; title: "Forget " + dev.name + "?"; hint: "The device will need to be paired again before use."
            buttons: [ Btn { text: "Cancel"; onClicked: Prefs.hide() }, Btn { text: "Forget"; on: true; onClicked: { const d = f.dev; Prefs.hide(); d.forget(); } } ] }
    }
}
