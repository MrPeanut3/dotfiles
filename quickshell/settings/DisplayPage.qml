import QtQuick
import Quickshell
import qs

// Monitors: how they stand next to each other (drag them), and each one's mode. A change asks to be kept and goes back by itself,
// so a mode the monitor can't show never leaves you with a black screen.
Page {
    id: page
    title: "Display"
    hint: "Monitors, resolution and colour temperature"

    property var mons: []
    property string picked: ""
    property string primary: mons.some(m => m.name === main.out.trim()) ? main.out.trim() : mons.length ? mons[0].name : ""
    readonly property var mon: mons.find(m => m.name === picked) || null
    readonly property var modes: mon ? mon.modes : []

    Read {
        id: list
        command: ["hyprctl", "monitors", "-j"]
        onDoneChanged: {
            try {
                page.mons = JSON.parse(out).map(m => ({ name: m.name, label: [m.make, m.model].filter(s => s).join(" ") || m.name, x: m.x, y: m.y, scale: m.scale, turn: m.transform,
                    size: m.width + "x" + m.height, hz: Math.round(m.refreshRate),
                    modes: [m.width + "x" + m.height + "@" + m.refreshRate + "Hz"].concat(m.availableModes).map(s => s.match(/^(\d+x\d+)@([\d.]+)/)).filter(s => s).map(s => ({ size: s[1], hz: Math.round(s[2]) })) }));
                page.picked = (page.mons.find(m => m.name === page.primary) || page.mons[0]).name;
            } catch (e) { console.warn("monitors:", e); }
        }
    }
    Read { id: main; command: ["sh", "-c", "head -n1 ~/.config/hyprland-config/primary 2>/dev/null"] }

    function spot(m) {      // its size on the desktop
        const s = m.size.split("x").map(Number), turned = m.turn % 2 === 1;
        return { w: (turned ? s[1] : s[0]) / m.scale, h: (turned ? s[0] : s[1]) / m.scale };
    }
    function change(name, values) { mons = mons.map(m => m.name === name ? Object.assign({}, m, values) : m); }
    function tryOut(values) { const before = mons; change(picked, values); Prefs.show(keep, { before: before }); }
    function each(list) { return list.filter((v, i) => list.indexOf(v) === i); }
    // let go of a dragged monitor: its sides stick to the others' when they are close
    function settle(name, x, y) {
        const me = spot(mons.find(m => m.name === name));
        let bx = [140, x], by = [140, y];
        for (const o of mons) {
            if (o.name === name) continue;
            const s = spot(o);
            for (const at of [o.x - me.w, o.x + s.w, o.x, o.x + s.w - me.w]) if (Math.abs(at - x) < bx[0]) bx = [Math.abs(at - x), at];
            for (const at of [o.y - me.h, o.y + s.h, o.y, o.y + s.h - me.h]) if (Math.abs(at - y) < by[0]) by = [Math.abs(at - y), at];
        }
        change(name, { x: Math.round(bx[1]), y: Math.round(by[1]) });
    }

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
                    readonly property bool on: page.picked === modelData.name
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
                        onReleased: if (drag.active) page.settle(screenBox.modelData.name, map.box.x + (screenBox.x - 2 - (map.width - map.box.w * map.k) / 2) / map.k, map.box.y + (screenBox.y - 2 - (map.height - map.box.h * map.k) / 2) / map.k)
                    }
                }
            }
        }
    }
    Group {
        title: page.mon ? page.mon.label + (page.mon.label === page.mon.name ? "" : "  ·  " + page.mon.name) : "Monitor"
        Line { title: "Primary display"; hint: "Used for the login screen and initial cursor position"
            Toggle { on: page.picked === page.primary; onToggled: page.primary = page.picked } }
        Line { title: "Resolution"
            Choice { start: page.mon ? page.mon.size : ""; options: page.each(page.modes.map(m => m.size)).map(s => [s, s.replace("x", " × ")])
                onPicked: v => page.tryOut({ size: v, hz: Math.max(...page.modes.filter(m => m.size === v).map(m => m.hz)) }) } }
        Line { title: "Refresh rate"
            Choice { start: page.mon ? page.mon.hz : 0; options: page.each(page.modes.filter(m => m.size === page.mon.size).map(m => m.hz)).sort((a, b) => b - a).map(h => [h, h + " Hz"])
                onPicked: v => page.tryOut({ hz: v }) } }
        Line { title: "Scale"
            Choice { start: page.mon ? page.mon.scale : 1; options: [1, 1.25, 1.5, 1.75, 2].map(s => [s, s * 100 + " %"]); onPicked: v => page.tryOut({ scale: v }) } }
        Line { title: "Orientation"
            Choice { start: page.mon ? page.mon.turn : 0; options: [[0, "Landscape"], [1, "Portrait"], [2, "Landscape (flipped)"], [3, "Portrait (flipped)"]]; onPicked: v => page.tryOut({ turn: v }) } }
    }
    Group {
        title: "Night light"
        Line { icon: "moon-stars"; title: "Night light"; hint: "Reduces blue light"; Toggle { key: "night"; start: NightLight.on } }
        Line { title: "Colour temperature"; off: !Prefs.get("night", NightLight.on); Amount { key: "kelvin"; start: 4000; from: 2500; to: 6000; step: 100; say: v => v + " K" } }
        Line { title: "Schedule"; off: !Prefs.get("night", NightLight.on); Choice { key: "nightWhen"; start: "always"; options: [["always", "Always on"], ["sunset", "Sunset to sunrise"]] } }
    }

    Component {
        id: keep
        Sheet {
            id: k
            property var before
            property int secs: 15
            property bool kept: false
            title: "Keep these display settings?"
            hint: "Reverting to the previous settings in " + secs + " seconds."
            Component.onDestruction: if (!kept) page.mons = before
            Timer { interval: 1000; repeat: true; running: true; onTriggered: if (--k.secs <= 0) Prefs.hide() }
            buttons: [ Btn { text: "Revert"; onClicked: Prefs.hide() }, Btn { text: "Keep changes"; on: true; onClicked: { k.kept = true; Prefs.hide(); } } ]
        }
    }
}
