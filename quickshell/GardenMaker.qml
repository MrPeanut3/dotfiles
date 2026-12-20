import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper Studio's garden maker, laid out like the fractal one: pick a flower (or Random) and a colour, Make variants gives six shapes to
// choose from (tick any number to save them together; ticked ones stay when more are made), the chosen one blooms live in a large preview,
// the bloom and weather are set beside it, and a "Save?" question comes at the end. A setting goes to the shown variant and every unticked
// one; a ticked one keeps its own. It also changes a saved garden (`editing`). Saved ones are folders in <wallpaper folder>/Garden/
// (bin/hc-garden); their picture is taken here.
Item {
    id: root
    property string monitor: ""
    property string editing: ""             // a saved garden being changed ("" = making new ones)
    signal finished(string saved)           // back to the library ("" = nothing saved)

    readonly property string tool: Quickshell.env("HOME") + "/.local/bin/hc-garden"
    readonly property var flowers: [["lily", "Lily", "#e8508a"], ["rose", "Rose", "#b0143c"], ["sunflower", "Sunflower", "#ffc83d"], ["tulip", "Tulip", "#ff8a3d"]]
    readonly property var base: ({ flower: "lily", colour: "#e8508a", bloom: 13, hold: 0, wind: 1, winddir: 1, rain: 0, fireflies: 0, particles: 1, cell: 4, seed: 3 })
    property string kind: ""                // the flower new variants get ("" = a random one each)
    property bool ownColour: false          // a colour was picked: Random keeps it instead of each flower's own
    property var draft: base                // what new variants are made from, and what the preview shows before there are any
    property var variants: []               // [{ id, s: settings }]
    property int picked: 0                  // id
    property var marked: []                 // ids ticked to be saved
    property int lastId: 0
    readonly property int maxMarked: 12
    readonly property var current: variants.find(v => v.id === picked) || null
    readonly property var s: current ? current.s : draft
    readonly property var toSave: marked.length ? variants.filter(v => marked.indexOf(v.id) >= 0) : current ? [current] : []
    property var waiting: []
    property int total: 0
    property bool saving: false
    property bool asking: false
    property bool changed: false
    property bool atlases: false
    property string error: ""
    readonly property var screen: { for (const sc of Quickshell.screens) if (sc.name === monitor) return sc; return Quickshell.screens[0] || null; }

    function seed() { return Math.floor(Math.random() * 997); }
    function colourOf(f) { const x = flowers.find(x => x[0] === f); return x ? x[2] : base.colour; }
    function generate() {
        if (saving) return;
        error = "";
        const add = [];
        for (let i = 0; i < 6; i++) {
            const f = kind || flowers[Math.floor(Math.random() * flowers.length)][0];
            add.push({ id: ++lastId, s: Object.assign({}, draft, { flower: f, colour: kind || ownColour ? draft.colour : colourOf(f), seed: seed() }) });
        }
        variants = variants.filter(v => marked.indexOf(v.id) >= 0).concat(add);      // the ticked ones stay
        picked = add[0].id;
        live.replay();
    }
    function start(from) {
        draft = from;
        if (editing) { variants = [{ id: ++lastId, s: from }]; picked = lastId; kind = from.flower; }
        changed = false;
    }
    function put(key, value) {
        if (saving) return;
        // the shown one and every unticked variant (they differ in shape); a ticked one in the preview keeps it to itself
        const alone = marked.indexOf(picked) >= 0 || key === "seed";
        if (!alone || !current) { const d = Object.assign({}, draft); d[key] = value; draft = d; }
        variants = variants.map(v => {
            if (v.id !== picked && (alone || marked.indexOf(v.id) >= 0)) return v;
            const n = Object.assign({}, v.s); n[key] = value;
            return { id: v.id, s: n };
        });
        changed = true;
    }
    // each flower comes in its own colour; it can still be changed afterwards
    function pickKind(f) {
        kind = f;
        if (!f) return;                     // Random: the next variants mix the flowers
        if (s.flower !== f) put("flower", f);
        if (!ownColour) put("colour", colourOf(f));
    }
    function setColour(c) { ownColour = true; put("colour", c); }
    function pick(id) { if (!saving) picked = id; }
    function mark(id) {
        if (saving) return;
        if (marked.indexOf(id) >= 0) marked = marked.filter(m => m !== id);
        else if (marked.length < maxMarked) marked = marked.concat([id]);
        else error = "Save these first: at most " + maxMarked + " at once";
    }

    // saving: write the folder, then take its picture, one garden at a time
    function save(andSet) {
        if (saving || !toSave.length) return;
        asking = false; error = "";
        if (editing && !changed) { finished(""); return; }
        // "and set": the one in the preview if it is among them, else the first
        saver.toSet = andSet ? (toSave.some(v => v.id === picked) ? picked : toSave[0].id) : 0;
        saver.shown = "";
        waiting = toSave; total = waiting.length; saving = true;
        saveNext();
    }
    function saveNext() {
        const v = waiting[0];
        if (!editing) picked = v.id;
        saver.job = v;
        shooter.settings = v.s;
        const cmd = [tool, "save", JSON.stringify(v.s)];
        if (editing) cmd.push(editing);
        saver.command = cmd;
        saver.running = true;
    }
    function saved(folder) {
        const v = saver.job;
        if (!saver.shown || v.id === saver.toSet) saver.shown = folder;
        if (v.id === saver.toSet) Wallpapers.set(root.monitor, folder);
        waiting = waiting.slice(1);
        if (!editing) {                     // saved: it leaves the variants
            marked = marked.filter(m => m !== v.id);
            variants = variants.filter(x => x.id !== v.id);
            picked = variants.length ? variants[0].id : 0;
        }
        if (waiting.length) Qt.callLater(saveNext);
        else { saving = false; finished(saver.shown); }
    }

    Process {
        running: true
        command: [root.tool, "atlas"]
        stderr: StdioCollector { id: atlasErr }
        onExited: code => { if (code === 0) root.atlases = true; else root.error = "No glyphs: " + atlasErr.text.trim().split("\n").pop(); }
    }
    // new ones start from the garden the monitor shows, if it shows one; a saved one from itself
    FileView {
        readonly property string shown: Wallpapers.of(root.monitor)
        path: root.editing ? root.editing + "/settings.json" : shown.endsWith(".garden") ? shown + "/settings.json" : ""
        printErrors: false
        onLoaded: { if (root.changed || root.variants.length) return; let got = {}; try { got = JSON.parse(text()); } catch (e) {} root.start(Object.assign({}, root.base, got)); }
        onLoadFailed: if (!root.changed && !root.variants.length) root.start(root.base)
    }
    Process {
        id: saver
        property var job: null
        property int toSet: 0
        property string shown: ""
        stdout: StdioCollector { id: out }
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code !== 0) { root.error = "Could not save it: " + err.text.trim().split("\n").pop(); root.saving = false; root.waiting = []; return; }    // the rest stay ticked
            shot.folder = out.text.trim().split("\n").pop();
            shot.restart();
        }
    }
    Timer {
        id: shot
        property string folder: ""
        interval: 600                       // the still flower needs a moment to be drawn with these settings
        onTriggered: {
            const f = folder;
            if (!shooter.grabToImage(r => { r.saveToFile(f + "/preview.png"); root.saved(f); })) root.saved(f);
        }
    }

    component Choice: Row {
        id: c
        property string label: ""
        property string key: ""
        property var options: []
        spacing: 3; height: 26
        T { width: 78; height: 26; text: c.label; font.pixelSize: 12; color: Theme.muted }
        Repeater {
            model: c.options
            Btn { required property var modelData; h: 24; text: modelData[1]; on: root.s[c.key] === modelData[0]; onClicked: root.put(c.key, modelData[0]) }
        }
    }

    // ---- left: the preview, Replay, and the variants ----
    Item {
        id: stage
        readonly property real thumbW: Math.floor(Math.min(150, (width - 40) / 6))
        // the preview gives way as ticked variants add rows under it
        readonly property int thumbRows: root.editing ? 1 : Math.ceil(Math.max(6, root.variants.length) / 6)
        readonly property real below: 62 + thumbRows * (Math.round(thumbW * 9 / 16) + 8)
        x: 12; y: 12; width: parent.width - controls.width - 36; height: parent.height - 24
        Rectangle {
            id: frame
            readonly property real sw: root.screen ? root.screen.width : 1920
            readonly property real sh: root.screen ? root.screen.height : 1080
            readonly property real k: Math.min((stage.width - 2) / sw, (stage.height - stage.below) / sh)
            x: (stage.width - width) / 2
            width: Math.round(sw * k) + 2; height: Math.round(sh * k) + 2
            color: "#000000"; border.width: 1; border.color: Theme.line
            Item {
                x: 1; y: 1; width: frame.width - 2; height: frame.height - 2; clip: true
                // behind the preview: the still flower whose picture a saved garden gets
                GardenFlower { id: shooter; width: 640; height: 360; frozen: true }
                Rectangle { anchors.fill: parent; color: "#000000" }
                Item {
                    width: frame.sw; height: frame.sh; scale: frame.k; transformOrigin: Item.TopLeft
                    layer.enabled: true; layer.smooth: true
                    layer.textureSize: Qt.size(Math.max(1, frame.width * 2), Math.max(1, frame.height * 2))
                    GardenFlower { id: live; anchors.fill: parent; settings: root.atlases ? root.s : null }
                }
            }
            Rectangle { anchors.fill: parent; visible: root.saving; color: Theme.bg; opacity: 0.85
                T { anchors.centerIn: parent; font.weight: Font.Medium; text: root.total > 1 ? "Saving " + (root.total - root.waiting.length + 1) + " of " + root.total + "…" : "Saving…" } }
        }
        Row {
            id: under
            x: frame.x; y: frame.height + 8; width: frame.width; height: 24; spacing: 10
            Btn { h: 24; text: "Replay bloom"; onClicked: live.replay() }
            T { height: 24; font.pixelSize: 12; color: Theme.muted; visible: !root.editing && !root.variants.length; text: "Pick a flower and a colour, then Make variants" }
        }
        Grid {
            visible: !root.editing
            y: under.y + under.height + 10; anchors.horizontalCenter: parent.horizontalCenter; columns: 6; spacing: 8
            Repeater {
                model: Math.max(6, root.variants.length)
                Rectangle {
                    id: th
                    required property int index
                    readonly property var v: root.variants[index] || null
                    readonly property int vid: v ? v.id : 0
                    readonly property bool ticked: vid !== 0 && root.marked.indexOf(vid) >= 0
                    width: stage.thumbW; height: Math.round(width * 9 / 16)
                    color: th.v ? "#000000" : Theme.raised
                    border.width: th.vid && th.vid === root.picked ? 2 : 1; border.color: th.vid && th.vid === root.picked ? Theme.accent : Theme.line
                    Item {
                        visible: th.v !== null
                        x: 2; y: 2; width: th.width - 4; height: th.height - 4; clip: true
                        Item {
                            width: 280; height: 158; scale: parent.width / 280; transformOrigin: Item.TopLeft
                            layer.enabled: true; layer.smooth: true
                            GardenFlower { anchors.fill: parent; frozen: true; settings: root.atlases && th.v ? Object.assign({}, th.v.s, { rain: 0, fireflies: 0, particles: 0, wind: 0 }) : null }
                        }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (th.vid) root.pick(th.vid) }
                    // tick it to save it with the others
                    Rectangle {
                        visible: th.vid !== 0
                        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 5; width: 22; height: 22
                        color: th.ticked ? Theme.accent : Theme.surface; border.width: 2; border.color: th.ticked ? Theme.accent : Theme.fg
                        Rectangle { anchors.centerIn: parent; width: 8; height: 8; visible: th.ticked; color: Theme.accentFg }
                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.mark(th.vid) }
                    }
                }
            }
        }
    }

    // ---- right: what to make, its colour, the bloom and the weather ----
    Column {
        id: controls
        anchors.right: parent.right; anchors.rightMargin: 12; y: 12; width: 340; spacing: 8
        Row {
            spacing: 6
            Btn { h: 28; text: "← Library"; onClicked: root.finished("") }
            T { height: 28; text: root.editing ? "Changing a garden" : "New garden"; font.weight: Font.Medium; leftPadding: 6 }
        }
        Flow {
            width: parent.width; spacing: 3
            Repeater {
                model: (root.editing ? [] : [["", "Random"]]).concat(root.flowers)
                Btn { required property var modelData; h: 26; text: modelData[1]; on: root.kind === modelData[0]; onClicked: root.pickKind(modelData[0]) }
            }
        }
        T { text: "Colour"; font.pixelSize: 12; font.weight: Font.Medium }
        ColourPicker { width: parent.width; value: root.s.colour; onPicked: c => root.setColour(c) }
        T { text: "Bloom and weather"; font.pixelSize: 12; font.weight: Font.Medium; topPadding: 2 }
        Column {
            width: parent.width; spacing: 5
            Choice { label: "Bloom takes"; key: "bloom"; options: [[6, "6 s"], [13, "13 s"], [30, "30 s"], [60, "1 min"]] }
            Choice { label: "Stays open"; key: "hold"; options: [[0, "Forever"], [60, "1 m"], [300, "5 m"], [900, "15 m"], [3600, "1 h"]] }
            Choice { label: "Wind"; key: "wind"; options: [[0, "Still"], [1, "Breeze"], [2.5, "Windy"], [5, "Storm"]] }
            Choice { label: "Blows"; key: "winddir"; options: [[-1, "Left"], [1, "Right"]] }
            Choice { label: "Rain"; key: "rain"; options: [[0, "Off"], [1, "Light"], [2.5, "Heavy"]] }
            Choice { label: "Fireflies"; key: "fireflies"; options: [[0, "Off"], [1, "Few"], [2.5, "Many"]] }
            Choice { label: "Pollen, stars"; key: "particles"; options: [[0, "Off"], [1, "Few"], [2.5, "Many"]] }
            Choice { label: "Characters"; key: "cell"; options: [[4, "Small"], [6, "Medium"], [8, "Large"]] }
        }
        Row {
            spacing: 8; topPadding: 4
            Btn { h: 34; visible: !root.editing; text: root.variants.length ? "Six more" : "Make variants"; on: !root.current; onClicked: root.generate() }
            Btn { h: 34; visible: root.editing !== ""; text: "Another shape"; onClicked: { root.put("seed", root.seed()); live.replay(); } }
            Btn { h: 34; visible: root.current !== null && !root.saving; text: root.marked.length > 1 ? "Done (" + root.marked.length + ")" : "Done"; on: true; onClicked: root.asking = true }
        }
        Row {
            visible: !root.editing && root.variants.length > 0
            spacing: 8
            Btn { h: 28; text: "Tick all"; onClicked: root.marked = root.variants.slice(0, root.maxMarked).map(v => v.id) }
            Btn { h: 28; visible: root.marked.length > 0; text: "Untick all"; onClicked: root.marked = [] }
            T { height: 28; color: Theme.muted; font.pixelSize: 12; text: root.marked.length ? root.marked.length + " ticked" : "Tick several to save them together" }
        }
        T { visible: root.error !== ""; width: parent.width; wrapMode: Text.WordWrap; text: root.error; color: Theme.accent; font.pixelSize: 12 }
    }

    // ---- save or not ----
    Rectangle {
        visible: root.asking
        anchors.fill: parent; color: "#aa000000"
        MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: {} }
        Panel {
            anchors.centerIn: parent; width: 520; height: 150
            Column {
                anchors.centerIn: parent; spacing: 16
                T { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 15; font.weight: Font.Medium
                    text: root.editing ? "Save the changes?" : root.toSave.length > 1 ? "Save these " + root.toSave.length + " gardens?" : "Save this garden?" }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
                    Btn { h: 32; text: "Save"; on: true; onClicked: root.save(false) }
                    Btn { h: 32; text: (root.toSave.length > 1 ? "Save, set the shown one on " : "Save and set on ") + root.monitor; onClicked: root.save(true) }
                    Btn { h: 32; text: "Not yet"; onClicked: root.asking = false }
                    Btn { h: 32; text: "Don't save"; onClicked: { root.asking = false; root.finished(""); } }
                }
            }
        }
    }
}
