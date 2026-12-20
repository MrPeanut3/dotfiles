import QtQuick
import Quickshell
import qs

// Monitors: how they stand next to each other (drag them), and each one's mode (Displays). After Save the new settings have to be
// confirmed, or they go back by themselves. Night light.
Page {
    id: page
    title: "Display"
    hint: "Monitors, resolution and colour temperature"
    error: Config.error

    readonly property var mons: Displays.next
    property string picked: ""
    readonly property string primary: Config.wanted("primary", Wallpapers.primary)
    readonly property var mon: mons.find(m => m.name === picked) || mons.find(m => m.name === primary) || mons[0] || null
    readonly property var night: Config.next("night")
    function spot(m) { return Displays.spot(m); }
    function change(values) { Displays.change(mon.name, values); }
    Component.onCompleted: Displays.look()

    Group {
        title: "Arrangement"
        Item {
            id: map
            width: parent.width; height: 220
            readonly property var box: {
                let l = Infinity, t = Infinity, r = -Infinity, b = -Infinity;
                for (const m of page.mons) { const s = page.spot(m); l = Math.min(l, m.x); t = Math.min(t, m.y); r = Math.max(r, m.x + s.w); b = Math.max(b, m.y + s.h); }
                return { x: l, y: t, w: Math.max(1, r - l), h: Math.max(1, b - t) };
            }
            readonly property real k: Math.min((width - 60) / box.w, (height - 50) / box.h)
            Repeater {
                model: page.mons
                Rectangle {
                    id: screenBox
                    required property var modelData
                    readonly property var s: page.spot(modelData)
                    readonly property bool on: !!page.mon && page.mon.name === modelData.name
                    x: (map.width - map.box.w * map.k) / 2 + (modelData.x - map.box.x) * map.k + 2
                    y: (map.height - map.box.h * map.k) / 2 + (modelData.y - map.box.y) * map.k + 2
                    width: s.w * map.k - 4; height: s.h * map.k - 4
                    color: on ? Theme.accentSoft : Theme.raised
                    border.width: 2; border.color: on ? Theme.accent : Theme.line
                    Column {
                        anchors.centerIn: parent; width: parent.width - 12; spacing: 2
                        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: screenBox.modelData.name; font.weight: Font.Medium }
                        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: screenBox.modelData.name === page.primary ? "Primary" : ""; visible: text !== ""; font.pixelSize: 11; color: Theme.muted }
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.SizeAllCursor; drag.target: screenBox
                        onPressed: page.picked = screenBox.modelData.name
                        onReleased: if (drag.active) Displays.move(screenBox.modelData.name, map.box.x + (screenBox.x - 2 - (map.width - map.box.w * map.k) / 2) / map.k, map.box.y + (screenBox.y - 2 - (map.height - map.box.h * map.k) / 2) / map.k)
                    }
                }
            }
        }
    }
    Group {
        title: page.mon ? page.mon.label + (page.mon.label === page.mon.name ? "" : "  ·  " + page.mon.name) : "Monitor"
        Line { title: "Primary display"; hint: "Sets the theme colours and where the pointer starts"; visible: page.mons.length > 1
            Toggle { on: !!page.mon && page.mon.name === page.primary; onToggled: if (!on) Config.want("display", "primary", page.mon.name, Wallpapers.primary) } }
        Line { title: "Resolution"
            Choice { start: page.mon ? page.mon.size : ""; options: page.mon ? Displays.sizes(page.mon).map(s => [s, s.replace("x", " × ")]) : []
                onPicked: v => page.change({ size: v, hz: Displays.rates(page.mon, v)[0], scale: page.scaleFor(v) }) } }
        Line { title: "Refresh rate"
            Choice { start: page.mon ? page.mon.hz : ""; options: page.mon ? Displays.rates(page.mon, page.mon.size).map(h => [h, Math.round(h) + " Hz"]) : []; onPicked: v => page.change({ hz: v }) } }
        Line { title: "Scale"
            Choice { start: page.mon ? page.mon.scale : 1; options: page.mon ? Displays.scales(page.mon).map(s => [s, Math.round(s * 100) + " %"]) : []; onPicked: v => page.change({ scale: v }) } }
        Line { title: "Orientation"
            Choice { start: page.mon ? page.mon.turn : 0; options: [[0, "Landscape"], [1, "Portrait"], [2, "Landscape (flipped)"], [3, "Portrait (flipped)"]]; onPicked: v => page.change({ turn: v }) } }
    }
    // the scale it has, if the new size can have it too
    function scaleFor(size) { const l = Displays.scales(Object.assign({}, mon, { size: size, scale: 1 })); return l.reduce((best, s) => Math.abs(s - mon.scale) < Math.abs(best - mon.scale) ? s : best, 1); }
    Group {
        title: "Night light"
        Line { icon: "moon-stars"; title: "Night light"; hint: "Reduces blue light"; Toggle { on: page.night.on; onToggled: Config.set("night", { on: !on }) } }
        Line { title: "Colour temperature"; off: !page.night.on; Amount { value: page.night.kelvin; from: 2500; to: 6000; step: 100; say: v => v + " K"; onMoved: v => Config.set("night", { kelvin: v }) } }
        Line { title: "Schedule"; off: !page.night.on; hint: page.night.when === "sunset" ? NightLight.hours : ""
            Choice { start: page.night.when; options: [["always", "Always on"], ["sunset", "Sunset to sunrise"]]; onPicked: v => Config.set("night", { when: v }) } }
    }
}
