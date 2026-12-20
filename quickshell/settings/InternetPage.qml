import QtQuick
import qs

// Wi-Fi networks and the cable, from NetworkManager.
Page {
    id: page
    title: "Internet"
    hint: "Wi-Fi and cable"

    readonly property bool wifi: !!Prefs.get("wifi", true)
    // nmcli -t writes ":" inside a value as "\:"; the name comes last, so only the first three are split off
    readonly property var networks: {
        const best = {};
        for (const line of scan.out.split("\n")) {
            const m = line.match(/^([* ]?):(\d+):([^:]*):(.+)$/);
            if (!m) continue;
            const n = { on: m[1] === "*", signal: Number(m[2]), locked: m[3] !== "" && m[3] !== "--", name: m[4].replace(/\\(.)/g, "$1") };
            if (!best[n.name] || n.on || (!best[n.name].on && n.signal > best[n.name].signal)) best[n.name] = n;
        }
        return Object.values(best).sort((a, b) => b.on - a.on || b.signal - a.signal);
    }
    readonly property var devices: cards.out.split("\n").map(l => l.split(":"))
    readonly property var cable: devices.find(d => d[1] === "ethernet") || null

    Read { id: scan; command: ["nmcli", "-t", "-f", "IN-USE,SIGNAL,SECURITY,SSID", "device", "wifi", "list", "--rescan", "no"] }
    Read { id: cards; command: ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device"] }

    Group {
        Line { icon: "wifi-high"; title: "Wi-Fi"; strong: true; hint: page.wifi ? "On" : "Off"; Toggle { key: "wifi"; start: true } }
        Line { icon: "network"; title: "Cable"; strong: true; visible: !!page.cable
            hint: page.cable && page.cable[2] === "connected" ? "Connected" : "Not plugged in" }
    }
    Group {
        title: "Networks"
        visible: page.wifi
        Line { visible: page.networks.length === 0; title: scan.done ? "No networks found" : "Looking for networks…" }
        Repeater {
            model: page.networks
            Line {
                id: net
                required property var modelData
                icon: "wifi-high"
                title: modelData.name; strong: modelData.on
                hint: modelData.on ? "Connected" : modelData.locked ? "Needs a password" : "Open"
                clickable: true
                onClicked: Prefs.show(modelData.on ? details : modelData.locked ? password : details, { net: modelData })
                T { height: 24; text: net.modelData.signal + " %"; font.pixelSize: 12; color: Theme.muted }
                Icon { visible: net.modelData.locked; anchors.verticalCenter: parent.verticalCenter; name: "lock"; size: 14; color: Theme.muted }
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "caret-right"; size: 12; color: Theme.muted }
            }
        }
    }
    Row {
        visible: page.wifi
        spacing: 8
        Btn { icon: "arrow-clockwise"; text: "Look again"; onClicked: scan.running = true }
        Btn { icon: "plus"; text: "Hidden network"; onClicked: Prefs.show(password, { net: null }) }
    }

    Component {
        id: password
        Sheet {
            id: ask
            property var net: null
            title: net ? "Connect to " + net.name : "Connect to a hidden network"
            hint: net ? "This network needs a password." : "Type its name exactly, and its password."
            function begin() { if (net) pass.take(); else name.take(); }
            Field { id: name; visible: !ask.net; width: parent.width; icon: "wifi-high"; hint: "Network name"; onAccepted: pass.take() }
            Field { id: pass; width: parent.width; icon: "lock"; hint: "Password"; secret: !seen.on; onAccepted: Prefs.hide() }
            Row { spacing: 10; Toggle { id: seen; onToggled: on = !on } T { height: 24; text: "Show the password"; font.pixelSize: 12 } }
            buttons: [ Btn { text: "Cancel"; onClicked: Prefs.hide() }, Btn { text: "Connect"; on: true; onClicked: Prefs.hide() } ]
        }
    }
    Component {
        id: details
        Sheet {
            property var net
            title: net.name
            hint: (net.on ? "Connected" : "Open network: others can see what you send") + " · signal " + net.signal + " %"
            buttons: [ Btn { text: "Forget"; visible: net.on; onClicked: Prefs.hide() }, Btn { text: "Close"; onClicked: Prefs.hide() },
                       Btn { text: net.on ? "Disconnect" : "Connect"; on: true; onClicked: Prefs.hide() } ]
        }
    }
}
