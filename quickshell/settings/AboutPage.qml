import QtQuick
import Quickshell
import qs

Page {
    id: page
    title: "About"
    hint: "System information and updates"
    readonly property var facts: info.out.split("\n").filter(l => l).map(l => l.split("\t"))
    // one "name<tab>value" per line
    Read { id: info; command: ["sh", "-c", "cd \"$1\" && printf 'Desktop version\\t%s\\n' \"$(git log -1 --format='%h, %cs')\"; printf 'Hyprland\\t%s\\n' \"$(hyprctl version -j | jq -r .tag)\"; printf 'Kernel\\t%s\\n' \"$(uname -r)\"; printf 'Processor\\t%s\\n' \"$(sed -n 's/^model name.*: //p' /proc/cpuinfo | head -n1)\"; awk '/^MemTotal/ {g = $2 / 1048576; printf \"Memory\\t%d GB\\n\", g == int(g) ? g : int(g) + 1}' /proc/meminfo", "sh", Quickshell.shellDir] }
    Group { Repeater { model: page.facts; Line { required property var modelData; height: 44; title: modelData[0]; T { height: 24; text: modelData[1] ?? ""; color: Theme.muted } } } }
    Group {
        title: "Updates"
        Line { title: "Automatic updates"; hint: "Check every 30 minutes"; Toggle { key: "autoUpdate"; start: false } }
        Line { title: "Software update"; Btn { icon: "arrow-clockwise"; text: "Check for updates"; onClicked: Prefs.show(note) } }
    }
    Component { id: note; Sheet { title: "Software update"; hint: "Available updates will be listed here before installation."; buttons: Btn { text: "Close"; on: true; onClicked: Prefs.hide() } } }
}
