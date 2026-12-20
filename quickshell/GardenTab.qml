// The picker's Garden tab: a live preview (the real renderer) and the flower's settings. "Set as wallpaper" (or Enter) keeps them in the
// library (Wallpaper Studio's Garden page) through bin/hc-garden and sets that garden. It starts from the monitor's garden, if it shows one.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: tab
    property string current: ""          // what this monitor shows now
    readonly property string script: Quickshell.env("HOME") + "/.local/bin/hc-garden"
    property var s: ({ flower: "lily", colour: "#e8508a", bloom: 13, hold: 0, wind: 1, winddir: 1, rain: 0, fireflies: 0, particles: 1, cell: 4, seed: 3 })
    property bool atlases: false
    property string error: ""
    property bool saved: false

    function put(key, value) { const n = Object.assign({}, s); n[key] = value; s = n; saved = false; }
    // each flower comes in its own colour; it can still be changed afterwards
    readonly property var colours: ({ lily: "#e8508a", rose: "#b0143c", sunflower: "#ffc83d", tulip: "#ff8a3d" })
    function pick(flower) { if (flower === s.flower) return; put("flower", flower); put("colour", colours[flower]); }
    function apply() {
        if (setter.running) return;
        error = "";
        setter.command = [script, "set", Shell.screenName, JSON.stringify(s)];
        setter.running = true;
    }

    Process {
        running: true
        command: [tab.script, "atlas"]
        stderr: StdioCollector { id: atlasErr }
        onExited: code => { if (code === 0) tab.atlases = true; else tab.error = "No glyphs: " + atlasErr.text.trim().split("\n").pop(); }
    }
    Process {
        id: setter
        stderr: StdioCollector { id: setErr }
        onExited: code => { if (code === 0) tab.saved = true; else tab.error = "Could not set it: " + setErr.text.trim().split("\n").pop(); }
    }
    FileView {
        path: tab.current.endsWith(".garden") ? tab.current + "/settings.json" : ""
        printErrors: false
        onLoaded: { try { const got = JSON.parse(text()); if (got.wind === undefined && got.sway !== undefined) got.wind = got.sway; delete got.sway; tab.s = Object.assign({}, tab.s, got); } catch (e) {} }
    }

    // preview, in the monitor's shape
    readonly property real aspect: Shell.targetScreen ? Shell.targetScreen.width / Shell.targetScreen.height : 16 / 9
    Rectangle {
        id: frame
        x: 8; y: 8
        height: Math.min(parent.height - 164, 540 / tab.aspect)
        width: height * tab.aspect
        color: "#000000"; border.width: 1; border.color: Theme.line
        GardenFlower { id: pv; anchors.fill: parent; anchors.margins: 1; clip: true; settings: tab.atlases ? tab.s : null }
    }
    Row {
        x: 8; y: parent.height - 40; spacing: 8
        Btn { text: "Set as wallpaper"; on: true; onClicked: tab.apply() }
        Btn { text: "Replay bloom"; onClicked: pv.replay() }
        Btn { text: "Shuffle"; onClicked: { tab.put("seed", Math.floor(Math.random() * 997)); pv.replay(); } }
        T { height: 30; font.pixelSize: 12; color: tab.error ? Theme.accent : Theme.muted; text: tab.error || (tab.saved ? "Set on " + Shell.screenName : "") }
    }

    // settings
    component Choice: Item {
        id: c
        property string label: ""
        property string key: ""
        property var options: []         // [[value, text], ...]
        width: parent.width; height: 52
        T { height: 18; text: c.label; font.pixelSize: 12; color: Theme.muted }
        Row {
            y: 20; spacing: 4
            Repeater {
                model: c.options
                Btn { required property var modelData; h: 26; text: modelData[1]; on: tab.s[c.key] === modelData[0]; onClicked: c.key === "flower" ? tab.pick(modelData[0]) : tab.put(c.key, modelData[0]) }
            }
        }
    }
    // the weather, under the preview: all of it adds up, and the wind pushes everything
    Column {
        x: 8; y: parent.height - 150; width: 540; spacing: 2
        Row {
            spacing: 24
            Choice { width: 300; label: "Wind"; key: "wind"; options: [[0, "Still"], [1, "Breeze"], [2.5, "Windy"], [5, "Storm"]] }
            Choice { width: 150; label: "Blows"; key: "winddir"; options: [[-1, "Left"], [1, "Right"]] }
        }
        Row {
            spacing: 24
            Choice { width: 220; label: "Rain"; key: "rain"; options: [[0, "Off"], [1, "Light"], [2.5, "Heavy"]] }
            Choice { width: 220; label: "Fireflies"; key: "fireflies"; options: [[0, "Off"], [1, "Few"], [2.5, "Many"]] }
        }
    }
    Column {
        x: 570; y: 8; width: parent.width - x - 8; spacing: 4
        Choice { label: "Flower"; key: "flower"; options: [["lily", "Lily"], ["rose", "Rose"], ["sunflower", "Sunflower"], ["tulip", "Tulip"]] }
        Item {
            width: parent.width; height: 62
            T { height: 18; text: "Colour"; font.pixelSize: 12; color: Theme.muted }
            Grid {
                y: 20; columns: 11; spacing: 4
                Repeater {
                    model: ["#e8508a", "#ff4d4d", "#ff8a3d", "#ffc83d", "#f5f0e8", "#8ad4ff", "#3a7bff", "#8a5cf0", "#c040c0", "#b0143c", "#34d399"]
                    Rectangle {
                        required property string modelData
                        width: 26; height: 26; color: modelData
                        border.width: tab.s.colour === modelData ? 3 : 1; border.color: tab.s.colour === modelData ? Theme.fg : Theme.line
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tab.put("colour", parent.modelData) }
                    }
                }
            }
        }
        Choice { label: "Bloom takes"; key: "bloom"; options: [[6, "6 s"], [13, "13 s"], [30, "30 s"], [60, "1 min"]] }
        Choice { label: "Stays open (then scatters and regrows)"; key: "hold"; options: [[0, "Forever"], [60, "1 min"], [300, "5 min"], [900, "15 min"], [3600, "1 h"]] }
        Choice { label: "Pollen and stars"; key: "particles"; options: [[0, "Off"], [1, "Few"], [2.5, "Many"]] }
        Choice { label: "Characters"; key: "cell"; options: [[4, "Small"], [6, "Medium"], [8, "Large"]] }
    }
}
