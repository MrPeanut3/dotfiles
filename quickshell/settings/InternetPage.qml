import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import qs

// Wi-Fi networks and the cable, from NetworkManager. Wi-Fi on or off is a setting (Save); connecting is done at once.
Page {
    id: page
    title: "Network"
    hint: "Wi-Fi and Ethernet"
    error: Config.error

    readonly property var devices: Networking.devices.values
    readonly property var radio: devices.find(d => d.type === DeviceType.Wifi) || null
    readonly property var cable: devices.find(d => d.type === DeviceType.Wired) || null
    readonly property bool wifi: Networking.wifiEnabled
    readonly property bool wanted: Config.wanted("wifi", wifi)
    readonly property var networks: radio && wifi ? radio.networks.values.filter(n => n.name).sort((a, b) => b.connected - a.connected || b.known - a.known || b.signalStrength - a.signalStrength) : []

    function open(n) { return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe; }
    function login(n) { return [WifiSecurityType.Wpa2Eap, WifiSecurityType.WpaEap, WifiSecurityType.Wpa3SuiteB192, WifiSecurityType.DynamicWep, WifiSecurityType.Leap].indexOf(n.security) >= 0; }     // a name and a password

    // look for networks while this page is open
    Binding { target: page.radio; property: "scannerEnabled"; value: !again.running; when: !!page.radio && page.wifi; restoreMode: Binding.RestoreBindingOrValue }
    Timer { id: again; interval: 300 }

    Group {
        Line { icon: "wifi-high"; title: "Wi-Fi"; strong: true; off: !page.radio || !Networking.wifiHardwareEnabled
            hint: !page.radio ? "No adapter found" : !Networking.wifiHardwareEnabled ? "Turned off by a switch on the computer" : page.wanted !== page.wifi ? "Save to turn " + (page.wanted ? "on" : "off") : page.wifi ? "On" : "Off"
            Toggle { on: !!page.radio && page.wanted; onToggled: Config.want("internet", "wifi", !on, page.wifi) } }
        Line { icon: "network"; title: "Ethernet"; strong: true; visible: !!page.cable
            hint: !page.cable ? "" : page.cable.connected ? "Connected" + (page.cable.linkSpeed > 0 ? " · " + page.cable.linkSpeed + " Mb/s" : "") : page.cable.hasLink ? "Disconnected" : "No cable" }
    }
    Group {
        title: "Available networks"
        visible: page.wifi && !!page.radio
        Line { visible: page.networks.length === 0; title: "Searching for networks…" }
        Repeater {
            model: ScriptModel { values: page.networks }
            Line {
                id: net
                required property var modelData
                icon: "wifi-high"
                title: modelData.name; strong: modelData.connected
                hint: modelData.state === ConnectionState.Connecting ? "Connecting…" : modelData.state === ConnectionState.Disconnecting ? "Disconnecting…" : modelData.connected ? "Connected" : modelData.known ? "Saved" : page.open(modelData) ? "Open" : "Secured"
                clickable: true
                onClicked: Prefs.show(modelData.connected || modelData.known || page.open(modelData) || page.login(modelData) ? details : password, { net: modelData })
                T { height: 24; text: Math.round(net.modelData.signalStrength * 100) + " %"; font.pixelSize: 12; color: Theme.muted }
                Icon { visible: !page.open(net.modelData); anchors.verticalCenter: parent.verticalCenter; name: "lock"; size: 14; color: Theme.muted }
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "caret-right"; size: 12; color: Theme.muted }
            }
        }
    }
    Row {
        visible: page.wifi && !!page.radio
        spacing: 8
        Btn { icon: "arrow-clockwise"; text: "Rescan"; onClicked: again.restart() }
        Btn { icon: "plus"; text: "Add hidden network"; onClicked: Prefs.show(hidden) }
    }

    function why(reason) {
        return reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiAuthTimeout || reason === ConnectionFailReason.WifiClientDisconnected ? "Could not connect. Check the password and try again."
            : reason === ConnectionFailReason.WifiNetworkLost ? "The network is out of range." : "Could not connect to the network.";
    }

    // Waits for a connection to come up: `up` or `down(message)`. Quickshell only tells of some failures, so one that was connecting
    // and stopped, or never answers, counts too.
    component Attempt: Item {
        id: at
        property var net
        property bool busy: false
        property bool begun: false
        signal up
        signal down(string message)
        function go(how) { begun = false; busy = true; how(); }
        function end(message) { if (!busy) return; busy = false; stopped.stop(); down(message); }
        Connections {
            target: at.net
            function onConnectedChanged() { if (at.busy && at.net.connected) { at.busy = false; at.up(); } }
            function onConnectionFailed(reason) { at.end(page.why(reason)); }
            function onStateChanged() { if (at.net.state === ConnectionState.Connecting) { at.begun = true; stopped.stop(); } else if (at.begun && at.net.state === ConnectionState.Disconnected) stopped.restart(); }
        }
        Timer { id: stopped; interval: 1500; onTriggered: at.end("Could not connect to the network.") }
        Timer { interval: 60000; running: at.busy; onTriggered: at.end("No answer from the network.") }
    }

    Component {
        id: password
        Sheet {
            id: ask
            property var net
            property string failed: ""
            readonly property alias busy: attempt.busy
            property bool fresh: false      // not a saved network before: one that never worked isn't kept
            Component.onCompleted: fresh = !net.known
            function leave() { const n = net, drop = fresh && !n.connected; if (attempt.busy) { attempt.busy = false; n.disconnect(); } if (drop && n.known) n.forget(); Prefs.hide(); }
            title: "Connect to " + net.name
            hint: failed || (busy ? "Connecting…" : "Enter the network password.")
            function begin() { pass.take(); }
            function go() { if (busy || pass.text.length < 8) { if (!busy) failed = "The password has at least 8 characters."; return; } failed = ""; attempt.go(() => net.connectWithPsk(pass.text)); }
            Attempt { id: attempt; net: ask.net; onUp: Prefs.hide(); onDown: m => { ask.failed = m; pass.take(); } }
            Field { id: pass; width: parent.width; icon: "lock"; hint: "Password"; secret: !seen.on; enabled: !ask.busy; onAccepted: ask.go() }
            Row { spacing: 10; Toggle { id: seen; onToggled: on = !on } T { height: 24; text: "Show password"; font.pixelSize: 12 } }
            buttons: [ Btn { text: "Cancel"; onClicked: ask.leave() }, Btn { text: "Connect"; on: true; opacity: ask.busy ? 0.45 : 1; onClicked: ask.go() } ]
        }
    }
    Component {
        id: details
        Sheet {
            id: d
            property var net
            property string failed: ""
            readonly property alias busy: attempt.busy
            readonly property bool special: page.login(net) && !net.known
            title: net.name
            hint: failed || (busy ? "Connecting…" : special ? "This network needs a user name. Set it up in the connection editor."
                : (net.connected ? "Connected" : net.known ? "Saved network" : "Open network, traffic is not encrypted") + " · Signal strength " + Math.round(net.signalStrength * 100) + " %")
            Attempt {
                id: attempt
                net: d.net; onUp: Prefs.hide()
                // a saved password that doesn't fit (any more): ask for it again
                onDown: m => { if (page.open(d.net) || page.login(d.net)) d.failed = m; else Prefs.show(password, { net: d.net, failed: m }); }
            }
            buttons: [ Btn { text: "Forget"; visible: d.net.known; onClicked: { d.net.forget(); Prefs.hide(); } }, Btn { text: "Close"; onClicked: Prefs.hide() },
                       Btn { text: d.special ? "Open editor" : d.net.connected ? "Disconnect" : "Connect"; on: true; opacity: d.busy ? 0.45 : 1
                           onClicked: { if (d.busy) return; if (d.special) { Quickshell.execDetached(["nm-connection-editor"]); Prefs.hide(); } else if (d.net.connected) { d.net.disconnect(); Prefs.hide(); } else { d.failed = ""; attempt.go(() => d.net.connect()); } } } ]
        }
    }
    Component {
        id: hidden
        Sheet {
            id: h
            title: "Add hidden network"
            hint: joining.running ? "Connecting…" : failed || "Enter the network name (SSID) and password."
            property string failed: ""
            function begin() { name.take(); }
            function go() { if (joining.running || !name.text.trim()) return; failed = ""; joining.running = true; }
            Field { id: name; width: parent.width; icon: "wifi-high"; hint: "Network name (SSID)"; onAccepted: pass.take() }
            Field { id: pass; width: parent.width; icon: "lock"; hint: "Password (empty for an open network)"; secret: !seen.on; onAccepted: h.go() }
            Row { spacing: 10; Toggle { id: seen; onToggled: on = !on } T { height: 24; text: "Show password"; font.pixelSize: 12 } }
            // the password goes in through stdin: a command line can be read by every program
            Process {
                id: joining
                stdinEnabled: true
                command: ["nmcli", "--wait", "40"].concat(pass.text ? ["--ask"] : [], ["device", "wifi", "connect", name.text.trim(), "hidden", "yes"])
                onStarted: { if (pass.text) write(pass.text + "\n"); stdinEnabled = false; }
                stderr: StdioCollector { id: cried }
                onExited: code => { stdinEnabled = true; if (code === 0) Prefs.hide(); else h.failed = cried.text.trim().split("\n").pop() || "Could not connect to the network."; }
            }
            buttons: [ Btn { text: "Cancel"; onClicked: Prefs.hide() }, Btn { text: "Connect"; on: true; opacity: joining.running || !name.text.trim() ? 0.45 : 1; onClicked: h.go() } ]
        }
    }
}
