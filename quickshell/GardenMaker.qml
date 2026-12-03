import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper Studio's garden: a live flower in a large preview, variants of its shape to pick or tick, every setting beside it, and a
// "Save?" question. Settings go to every unticked variant; a ticked one keeps its own. It also changes a saved garden (`editing`). Saved ones are folders in
// <wallpaper folder>/Garden/ (bin/hc-garden); their picture is taken here.
Item {
    id: root
    property string monitor: ""
    property string editing: ""             // a saved garden being changed ("" = new ones)
    signal finished(string saved)

    readonly property string tool: Quickshell.env("HOME") + "/.local/bin/hc-garden"
    readonly property var flowers: [["lily", "Lily", "#e8508a"], ["rose", "Rose", "#b0143c"], ["sunflower", "Sunflower", "#ffc83d"], ["tulip", "Tulip", "#ff8a3d"]]
    readonly property var base: ({ flower: "lily", colour: "#e8508a", bloom: 13, hold: 0, wind: 1, winddir: 1, rain: 0, fireflies: 0, particles: 1, cell: 4, seed: 3 })
    property var variants: []               // [{ id, s: settings }]
    property int picked: 0                  // id
    property var marked: []                 // ids ticked to be saved
    property int lastId: 0
    readonly property int maxMarked: 12
    readonly property var current: variants.find(v => v.id === picked) || null
    readonly property var s: current ? current.s : base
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
    function more(from, count) {
        const add = [];
        for (let i = 0; i < count; i++) add.push({ id: ++lastId, s: Object.assign({}, from, { seed: seed() }) });
        variants = variants.filter(v => marked.indexOf(v.id) >= 0).concat(add);     // the ticked ones stay
        picked = add[0].id;
    }
    function start(from) {
        if (editing) { variants = [{ id: ++lastId, s: from }]; picked = lastId; }
        else { more(from, 5); variants = [{ id: ++lastId, s: from }].concat(variants); picked = lastId; }
        changed = false;
    }
    function put(key, value) {
        if (!current || saving) return;
        // an unticked one in the preview: the change goes to every unticked variant (they differ in shape). A ticked one keeps to itself.
        const alone = marked.indexOf(picked) >= 0 || key === "seed";
        variants = variants.map(v => {
            if (v.id !== picked && (alone || marked.indexOf(v.id) >= 0)) return v;
            const n = Object.assign({}, v.s); n[key] = value;
            return { id: v.id, s: n };
        });
        changed = true;
    }
    // each flower comes in its own colour; it can still be changed afterwards
    function flower(f) { if (f[0] === s.flower) return; put("flower", f[0]); put("colour", f[2]); }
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
        saver.toSet = andSet ? (toSave.some(v => v.id === picked) ? picked : toSave[0].id) : 0;
        saver.shown = "";
        waiting = toSave; total = waiting.length; saving = true;
        saveNext();
    }
    function saveNext() {
        const v = waiting[0];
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
        if (!editing) { marked = marked.filter(m => m !== v.id); variants = variants.filter(x => x.id !== v.id); }
        if (waiting.length) Qt.callLater(saveNext);
        else { saving = false; finished(saver.shown); }
    }

    Process {
        running: true
        command: [root.tool, "atlas"]
        stderr: StdioCollector { id: atlasErr }
        onExited: code => { if (code === 0) root.atlases = true; else root.error = "No glyphs: " + atlasErr.text.trim().split("\n").pop(); }
    }
    // a new garden starts from what the monitor has; a saved one from itself
    FileView {
        id: from
        path: root.editing ? root.editing + "/settings.json" : Theme.stateDir + "/garden/" + root.monitor + ".garden/settings.json"
        printErrors: false
        onLoaded: { if (root.variants.length) return; let got = {}; try { got = JSON.parse(text()); } catch (e) {} root.start(Object.assign({}, root.base, got)); }
        onLoadFailed: if (!root.variants.length) root.start(root.base)
    }
    Process {
        id: saver
        property var job: null
        property int toSet: 0
        property string shown: ""
        stdout: StdioCollector { id: out }
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code !== 0) { root.error = "Could not save it: " + err.text.trim().split("\n").pop(); root.saving = false; root.waiting = []; return; }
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
        T { width: 74; height: 26; text: c.label; font.pixelSize: 12; color: Theme.muted }
        Repeater {
            model: c.options
            Btn { required property var modelData; h: 24; text: modelData[1]; on: root.s[c.key] === modelData[0]; onClicked: root.put(c.key, modelData[0]) }
        }
    }

    Item {
        id: stage
        x: 12; y: 12; width: parent.width - controls.width - 36; height: parent.height - 24
        readonly property real thumbW: Math.floor(Math.min(150, (width - 40) / 6))
        readonly property int thumbRows: root.editing ? 0 : Math.max(1, Math.ceil(root.variants.length / 6))
        readonly property real below: 40 + thumbRows * (Math.round(thumbW * 9 / 16) + 8)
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
                    GardenFlower { id: live; anchors.fill: parent; settings: root.atlases && root.current ? root.s : null }
                }
            }
            Rectangle { anchors.fill: parent; visible: root.saving; color: Theme.bg; opacity: 0.85
                T { anchors.centerIn: parent; font.weight: Font.Medium; text: root.total > 1 ? "Saving " + (root.total - root.waiting.length + 1) + " of " + root.total + "…" : "Saving…" } }
        }
        Row {
            id: under
            x: frame.x; y: frame.height + 6; height: 28; spacing: 8
            Btn { h: 28; text: "Replay bloom"; onClicked: live.replay() }
            T { height: 28; color: Theme.muted; font.pixelSize: 12; visible: !root.editing; text: root.marked.length ? root.marked.length + " ticked" : "Tick several to save them together" }
        }
        Grid {
            visible: !root.editing
            y: under.y + under.height + 8; anchors.horizontalCenter: parent.horizontalCenter; columns: 6; spacing: 8
            Repeater {
                model: root.variants.map(v => v.id)
                Rectangle {
                    id: th
                    required property int modelData
                    readonly property var v: root.variants.find(x => x.id === modelData) || null
                    readonly property bool ticked: root.marked.indexOf(modelData) >= 0
                    width: stage.thumbW; height: Math.round(width * 9 / 16)
                    color: "#000000"; border.width: modelData === root.picked ? 2 : 1; border.color: modelData === root.picked ? Theme.accent : Theme.line
                    Item {
                        x: 2; y: 2; width: th.width - 4; height: th.height - 4; clip: true
                        Item {
                            width: 280; height: 158; scale: parent.width / 280; transformOrigin: Item.TopLeft
                            layer.enabled: true; layer.smooth: true
                            GardenFlower { anchors.fill: parent; frozen: true; settings: root.atlases && th.v ? Object.assign({}, th.v.s, { rain: 0, fireflies: 0, particles: 0, wind: 0 }) : null }
                        }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (!root.saving) root.picked = th.modelData }
                    Rectangle {
                        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 5; width: 22; height: 22
                        color: th.ticked ? Theme.accent : Theme.surface; border.width: 2; border.color: th.ticked ? Theme.accent : Theme.fg
                        Rectangle { anchors.centerIn: parent; width: 8; height: 8; visible: th.ticked; color: Theme.accentFg }
                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.mark(th.modelData) }
                    }
                }
            }
        }
    }

    Column {
        id: controls
        anchors.right: parent.right; anchors.rightMargin: 12; y: 12; width: 340; spacing: 6
        Row {
            spacing: 6
            Btn { h: 28; text: "← Library"; onClicked: root.finished("") }
            T { height: 28; text: root.editing ? "Changing a garden" : "New garden"; font.weight: Font.Medium; leftPadding: 6 }
        }
        Row {
            spacing: 4
            Repeater { model: root.flowers; Btn { required property var modelData; h: 28; text: modelData[1]; on: root.s.flower === modelData[0]; onClicked: root.flower(modelData) } }
        }
        ColourPicker { width: parent.width; value: root.s.colour; onPicked: c => root.put("colour", c) }
        Choice { label: "Bloom takes"; key: "bloom"; options: [[6, "6 s"], [13, "13 s"], [30, "30 s"], [60, "1 min"]] }
        Choice { label: "Stays open"; key: "hold"; options: [[0, "Forever"], [60, "1 m"], [300, "5 m"], [900, "15 m"], [3600, "1 h"]] }
        Choice { label: "Wind"; key: "wind"; options: [[0, "Still"], [1, "Breeze"], [2.5, "Windy"], [5, "Storm"]] }
        Choice { label: "Blows"; key: "winddir"; options: [[-1, "Left"], [1, "Right"]] }
        Choice { label: "Rain"; key: "rain"; options: [[0, "Off"], [1, "Light"], [2.5, "Heavy"]] }
        Choice { label: "Fireflies"; key: "fireflies"; options: [[0, "Off"], [1, "Few"], [2.5, "Many"]] }
        Choice { label: "Pollen, stars"; key: "particles"; options: [[0, "Off"], [1, "Few"], [2.5, "Many"]] }
        Choice { label: "Characters"; key: "cell"; options: [[4, "Small"], [6, "Medium"], [8, "Large"]] }
        Row {
            spacing: 8; topPadding: 4
            Btn { h: 32; visible: !root.editing; text: "Six more"; onClicked: { root.more(root.s, 6); live.replay(); } }
            Btn { h: 32; visible: root.editing !== ""; text: "Another shape"; onClicked: { root.put("seed", root.seed()); live.replay(); } }
            Btn { h: 32; text: root.marked.length > 1 ? "Done (" + root.marked.length + ")" : "Done"; on: true; onClicked: root.asking = true }
        }
        T { visible: root.error !== ""; width: parent.width; wrapMode: Text.WordWrap; text: root.error; color: Theme.accent; font.pixelSize: 12 }
    }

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
