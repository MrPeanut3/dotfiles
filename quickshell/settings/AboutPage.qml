import QtQuick
import Quickshell
import qs

Page {
    id: page
    title: "About"
    hint: "System information and updates"
    error: Config.error
    readonly property var facts: info.out.split("\n").filter(l => l).map(l => l.split("\t"))
    // one "name<tab>value" per line
    Read { id: info; command: ["sh", "-c", "cd \"$1\" && printf 'Desktop version\\t%s\\n' \"$(git log -1 --format='%h, %cs')\"; printf 'Hyprland\\t%s\\n' \"$(hyprctl version -j | jq -r .tag)\"; printf 'Kernel\\t%s\\n' \"$(uname -r)\"; printf 'Processor\\t%s\\n' \"$(sed -n 's/^model name.*: //p' /proc/cpuinfo | head -n1)\"; awk '/^MemTotal/ {g = $2 / 1048576; printf \"Memory\\t%d GB\\n\", g == int(g) ? g : int(g) + 1}' /proc/meminfo", "sh", Quickshell.shellDir] }
    Group { Repeater { model: page.facts; Line { required property var modelData; height: 44; title: modelData[0]; T { height: 24; text: modelData[1] ?? ""; color: Theme.muted } } } }
    Read { id: auto; command: [Config.bin + "hc-update", "auto"] }
    Connections { target: Config; function onDone() { auto.running = true; } }
    readonly property bool autoNow: auto.out.trim() === "on"
    Group {
        title: "Updates"
        Line { title: "Automatic updates"; hint: "Checks every 30 minutes and asks when a password is needed"; off: !auto.done
            Toggle { on: Config.wanted("autoUpdate", page.autoNow); onToggled: Config.want("about", "autoUpdate", !on, page.autoNow) } }
        Line { title: "Software update"; Btn { icon: "arrow-clockwise"; text: "Check for updates"; onClicked: Prefs.show(updates) } }
    }
    Component {
        id: updates
        Sheet {
            id: u
            property var found: null
            title: "Software update"
            hint: !found ? "Checking for updates…" : found.count ? found.count + (found.count === 1 ? " update" : " updates") + " available" : found.why && !found.can && found.why.indexOf("reached") > 0 ? found.why : "This desktop is up to date."
            Read { command: [Config.bin + "hc-update", "check"]; onDoneChanged: { try { u.found = JSON.parse(out); } catch (e) { u.found = { count: 0, changes: [], can: false, why: "The update server could not be reached" }; } } }
            Column {
                visible: !!u.found && u.found.count > 0; width: parent.width; spacing: 4
                Repeater { model: u.found ? u.found.changes : []; T { required property string modelData; width: parent.width; elide: Text.ElideRight; text: "•  " + modelData; font.pixelSize: 12 } }
                T { visible: !!u.found && u.found.count > u.found.changes.length; text: u.found ? "and " + (u.found.count - u.found.changes.length) + " more" : ""; font.pixelSize: 12; color: Theme.muted }
                T { visible: !!u.found && !u.found.can; width: parent.width; topPadding: 6; wrapMode: Text.WordWrap; text: u.found ? u.found.why + "." : ""; font.pixelSize: 12; color: Theme.muted }
            }
            buttons: [ Btn { text: "Close"; onClicked: Prefs.hide() }, Btn { visible: !!u.found && u.found.count > 0 && u.found.can; text: "Install"; on: true; onClicked: { Quickshell.execDetached([Config.bin + "hc-update", "install"]); Prefs.hide(); } } ]
        }
    }
}
