import QtQuick
import Quickshell
import qs

// A keyboard that shows which shortcuts there are. Hold or click keys: with Super down, every key that does something with Super lights
// up, and the strip at the top says what the whole combination does. Real keys come in through take() and letGo() (KeybindsPage).
Item {
    id: board
    property var mods: []               // picked modifiers, e.g. ["SUPER"]
    property string key: ""             // picked key as Hyprland names it, e.g. "d" or "slash"
    readonly property string combo: Shortcuts.join(mods, key)
    property var held: []               // real modifier keys that are down now
    property bool stale: false          // a full combination is shown and let go: the next key starts a new one
    property var names: ({})            // keycode -> [name, character, with Shift] (data/keymap.py)
    default property alias strip: strip.data
    signal chosen()                     // a whole combination was picked

    property string size: "100"         // per cent of a full keyboard: 100, 80 (no number pad), 75 or 60
    property string form: "ansi"        // or "iso": tall Enter, one more key next to the left Shift
    readonly property int pad: 12
    readonly property real cols: ({ "100": 22.5, "80": 18.25, "75": 16, "60": 15 })[size]
    readonly property bool hasF: size !== "60"                     // has the function keys
    readonly property real u: Math.min(52, Math.floor((width - 2 * pad - 8) / cols))
    readonly property real keysH: u * (hasF ? 6.4 : 5)
    implicitHeight: 62 + keysH + 22

    // every key: [keycode, x, y, width, height] in key widths; y 0 = the function keys, which stand a little apart
    readonly property var keys: {
        const out = [], iso = form === "iso", full = size === "100", nav = full || size === "80", side = size === "75";
        const row = (y, x, list) => { for (const k of list) { const w = k[1] || 1; if (k[0]) out.push([k[0], x, y, w, k[2] || 1]); x += w; } };
        const run = (from, to) => { const l = []; for (let c = from; c <= to; c++) l.push([c]); return l; };
        const f = run(67, 76).concat([[95], [96]]);
        if (side) row(0, 0, [[9], [0]].concat(f, [[107], [119]]));
        else if (nav) { row(0, 0, [[9]]); row(0, 2, f.slice(0, 4)); row(0, 6.5, f.slice(4, 8)); row(0, 11, f.slice(8, 12)); row(0, 15.25, [[107], [78], [127]]); }
        row(1, 0, [[size === "60" ? 9 : 49]].concat(run(10, 21), [[22, 2]]));
        row(2, 0, [[23, 1.5]].concat(run(24, 35), [iso ? [36, 1.5, 2] : [51, 1.5]]));
        row(3, 0, [[66, 1.75]].concat(run(38, 48), iso ? [[51]] : [[36, 2.25]]));
        row(4, 0, (iso ? [[50, 1.25], [94]] : [[50, 2.25]]).concat(run(52, 61), [[62, side ? 1.75 : 2.75]]));
        if (side) {
            row(5, 0, [[37, 1.25], [133, 1.25], [64, 1.25], [65, 6.25], [108], [135], [105], [113], [116], [114]]);
            row(1, 15, [[112]]); row(2, 15, [[117]]); row(3, 15, [[110]]); row(4, 14, [[111], [115]]);
        } else row(5, 0, [[37, 1.25], [133, 1.25], [64, 1.25], [65, 6.25], [108, 1.25], [134, 1.25], [135, 1.25], [105, 1.25]]);
        if (nav) { row(1, 15.25, [[118], [110], [112]]); row(2, 15.25, [[119], [115], [117]]); row(4, 16.25, [[111]]); row(5, 15.25, [[113], [116], [114]]); }
        if (full) { row(1, 18.5, [[77], [106], [63], [82]]); row(2, 18.5, [[79], [80], [81], [86, 1, 2]]); row(3, 18.5, [[83], [84], [85]]); row(4, 18.5, [[87], [88], [89], [104, 1, 2]]); row(5, 18.5, [[90, 2], [91]]); }
        return out;
    }
    readonly property var words: ({ 9: "ESC", 22: "BACKSPACE", 23: "TAB", 36: "ENTER", 37: "CTRL", 50: "SHIFT", 62: "SHIFT", 64: "ALT", 66: "CAPS", 77: "NUM", 78: "SCROLL", 104: "ENTER", 105: "CTRL", 107: "PRINT",
        108: "ALT", 110: "HOME", 111: "▲", 112: "PG UP", 113: "◀", 114: "▶", 115: "END", 116: "▼", 117: "PG DN", 118: "INS", 119: "DEL", 127: "PAUSE", 133: "SUPER", 134: "SUPER", 135: "MENU" })
    // the number pad by what is printed on it, whatever Num Lock says; and the space bar
    readonly property var marks: ({ 63: "*", 65: "", 79: "7", 80: "8", 81: "9", 82: "-", 83: "4", 84: "5", 85: "6", 86: "+", 87: "1", 88: "2", 89: "3", 90: "0", 91: ".", 106: "/" })
    readonly property var modOf: ({ 50: "SHIFT", 62: "SHIFT", 37: "CTRL", 105: "CTRL", 64: "ALT", 108: nameOf(108).indexOf("Alt") === 0 ? "ALT" : "", 133: "SUPER", 134: "SUPER" })
    readonly property var pad10: [63, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 104, 106]        // the number pad: by place, so Num Lock doesn't matter

    function nameOf(code) { return pad10.indexOf(code) >= 0 ? "code:" + code : names[code] ? names[code][0] : "code:" + code; }

    // ---- which keys do something: name -> "exact" (with the picked modifiers) or "some" (with any) ----
    readonly property var used: {
        const out = {};
        for (const e of Shortcuts.entries) {
            if (!e.on) continue;
            const p = Shortcuts.parse(e.keys), k = p.key.toLowerCase();
            if (p.mods.length === mods.length && p.mods.every(m => mods.indexOf(m) >= 0)) out[k] = "exact";
            else if (!out[k]) out[k] = "some";
        }
        return out;
    }

    // ---- input ----
    function clear() { mods = []; key = ""; stale = false; }
    function show(keys) { const p = Shortcuts.parse(keys); mods = p.mods; key = p.key; stale = true; }
    function press(code) {              // clicked: modifiers stay down until clicked again
        const m = modOf[code];
        if (m === "") return;
        if (m) { if (stale) { key = ""; stale = false; } mods = mods.indexOf(m) >= 0 ? mods.filter(x => x !== m) : mods.concat([m]); return; }
        const n = nameOf(code);
        if (key.toLowerCase() === n.toLowerCase()) { key = ""; return; }
        key = n; chosen();
    }
    function take(code) {               // a real key went down
        const m = modOf[code];
        if (m === "") return;
        if (m) {
            if (held.indexOf(code) < 0) held = held.concat([code]);
            key = ""; stale = false;
            mods = Shortcuts.modNames.filter(x => held.some(c => modOf[c] === x));
            return;
        }
        mods = Shortcuts.modNames.filter(x => held.some(c => modOf[c] === x));
        key = nameOf(code); stale = true; chosen();
    }
    function letGo(code) {
        if (held.indexOf(code) < 0) return;
        held = held.filter(c => c !== code);
        if (!key) mods = Shortcuts.modNames.filter(x => held.some(c => modOf[c] === x));      // only modifiers: they go out again
    }
    function drop() { held = []; if (!key) mods = []; }

    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1); }
    readonly property color body: mix(Theme.bg, Theme.accent, 0.2)

    // ---- the case: a front edge, the body, and a raised back with the strip in it ----
    Rectangle { x: 0; y: 8; width: parent.width; height: parent.height - 8; color: board.mix(Theme.bg, Theme.accent, 0.1); border.width: Theme.outlineW; border.color: Theme.outline }
    Rectangle {
        id: deck
        width: parent.width; height: parent.height - 9
        border.width: Theme.outlineW; border.color: Theme.outline
        gradient: Gradient {
            GradientStop { position: 0; color: board.mix(Theme.bg, Theme.accent, 0.3) }
            GradientStop { position: 0.16; color: board.body }
            GradientStop { position: 1; color: board.mix(Theme.bg, Theme.accent, 0.15) }
        }
        MouseArea { anchors.fill: parent; onClicked: board.clear() }
    }
    Rectangle {
        x: board.pad; y: 10; width: parent.width - 2 * board.pad; height: 42
        color: board.mix(Theme.bg, Theme.accent, 0.05); border.width: 1; border.color: Theme.line
        Image { anchors.fill: parent; anchors.margins: 3; fillMode: Image.Tile; opacity: 0.5        // the grille
            source: "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="5" height="5"><rect x="1" y="1" width="2" height="2" fill="' + board.body + '"/></svg>') }
        Item { id: strip; anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8 }
    }
    Rectangle {         // the well the keys stand in
        x: board.pad; y: 60; width: parent.width - 2 * board.pad; height: board.keysH + 8
        color: Qt.darker(Theme.bg, 1.6); border.width: 1; border.color: Theme.line
    }
    Item {
        id: field
        x: (parent.width - board.u * board.cols) / 2; y: 64; width: board.u * board.cols
        component Grille: Rectangle { color: board.mix(Theme.bg, Theme.accent, 0.2); border.width: 1; border.color: Theme.line }
        Grille { visible: board.size === "75"; x: board.u * 1.25; y: board.u * 0.12; width: board.u * 0.5; height: board.u * 0.95 }
        Grille { visible: board.size === "100"; x: board.u * 18.5 + 2; y: board.u * 0.12; width: board.u * 4 - 4; height: board.u * 0.95 }
        Repeater {
            model: board.keys
            Item {
                id: cell
                required property var modelData
                readonly property int code: modelData[0]
                readonly property bool far: modelData[2] === 0          // the function keys
                readonly property string mod: board.modOf[code] || ""
                readonly property string name: board.nameOf(code).toLowerCase()
                readonly property var typed: board.names[code] || ["", "", ""]
                readonly property bool word: board.words[code] !== undefined
                readonly property bool mark: board.marks[code] !== undefined
                readonly property bool two: !word && !mark && typed[2] !== "" && typed[1].toUpperCase() !== typed[2]
                readonly property bool down: mod ? board.mods.indexOf(mod) >= 0 : board.key.toLowerCase() === name
                readonly property string use: mod ? "" : board.used[name] || board.used[typed[0].toLowerCase()] || ""
                readonly property bool lit: use === "exact" && (board.mods.length > 0 || down)
                x: board.u * modelData[1]; y: far ? 0 : board.u * (modelData[2] - 1 + (board.hasF ? 1.4 : 0))
                width: board.u * modelData[3]; height: board.u * (far ? 1.35 : modelData[4])
                KeyCap {
                    anchors.fill: parent; anchors.margins: 1.5; anchors.bottomMargin: cell.far ? 6 : 1.5
                    tall: cell.far
                    notch: cell.code === 36 && cell.modelData[4] === 2 ? board.u * 0.25 : 0         // the ISO Enter is narrower below
                    down: cell.down || km.pressed
                    legend: cell.word ? board.words[cell.code] : cell.mark ? board.marks[cell.code] : cell.far ? cell.typed[0] : cell.two ? cell.typed[1] : cell.typed[1].toUpperCase()
                    upper: cell.two ? cell.typed[2] : ""
                    base: cell.down ? Theme.fg : cell.lit ? Theme.accent : board.mods.length === 0 && cell.use ? board.mix(Theme.bg, Theme.accent, 0.52)
                        : cell.word ? board.mix(Theme.bg, Theme.accent, 0.26) : board.mix(Theme.bg, Theme.fg, 0.2)
                    ink: cell.down ? Theme.bg : cell.lit ? Theme.accentFg : Theme.fg
                }
                MouseArea { id: km; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: board.press(cell.code) }
            }
        }
    }
}
