import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper Studio's fractal generator: six variants to choose from (tick any number to save them together; ticked ones stay when more are made), the chosen one drawn live in a large preview (scroll on it to zoom; a
// depth slider for deep zooms), a full colour picker with palettes and five editable colours, and a "Save?" question at the end.
// It also repaints a fractal that is already a wallpaper (`editing`).
Item {
    id: root
    property string monitor: ""
    property string editing: ""             // a fractal wallpaper being repainted ("" = making new ones)
    signal finished(string saved)           // back to the library ("" = nothing saved)

    readonly property string tool: Quickshell.env("HOME") + "/.local/bin/hc-fractal"
    property string colour: "#3aa0ff"
    property bool dive: false
    property bool picture: false
    property string kind: ""
    property var variants: []
    property string picked: ""
    property var meta: null                 // the picked pack's manifest
    property var palettes: []               // round the colour: [{ name, colours }]
    property var marked: []                 // the variants ticked to be saved
    property var colourings: ({})           // pack -> the five colours chosen for it
    readonly property var own: colourings[pack] || null     // (null = the pack's own)
    readonly property var toSave: editing ? [editing] : marked.length ? variants.filter(p => marked.indexOf(p) >= 0) : picked ? [picked] : []
    readonly property int maxMarked: 12
    property var waiting: []                // being saved: what is left
    property int total: 0
    property int slot: -1                   // which of the five the colour picker edits (-1 = the main colour)
    property bool asking: false
    property string error: ""
    readonly property bool making: maker.running
    readonly property bool saving: saver.running
    readonly property string pack: editing || picked
    readonly property bool paintable: meta !== null && meta.live === "fractal"     // a baked picture can't be repainted on the screen
    readonly property var shownColours: own || (meta && meta.palette ? meta.palette : [])
    readonly property var screen: { for (const s of Quickshell.screens) if (s.name === monitor) return s; return Quickshell.screens[0] || null; }
    readonly property string previewName: "studio-preview"

    readonly property var kinds: [["", "Random"], ["deep", "Spirals"], ["julia", "Julia"], ["juliapow", "Julia n"], ["mandelbrot", "Mandelbrot"], ["multibrot", "Multibrot"],
                                  ["newton", "Newton"], ["sinejulia", "Sine"], ["newtonsin", "Newton sine"], ["kali", "Kali"], ["flow", "Flow"], ["smoke", "Smoke"]]
    function kindOk(k) { return !dive || ["kali", "flow", "smoke"].indexOf(k) < 0; }

    function generate() {
        if (making || saving) return;
        error = ""; slot = -1;
        variants = variants.filter(p => marked.indexOf(p) >= 0);        // the ticked ones stay
        picked = variants[0] || "";
        const cmd = [tool, "variants", colour];
        if (variants.length) cmd.push("--keep", variants.join(","));
        if (dive) cmd.push("--zoom"); else if (picture) cmd.push("--picture");
        if (kind) cmd.push("--kind", kind);
        maker.command = cmd;
        maker.running = true;
    }
    function pick(path) { if (saving) return; picked = path; slot = -1; }
    function paint(colours) { const all = Object.assign({}, colourings); if (colours) all[pack] = colours; else delete all[pack]; colourings = all; }
    function mark(path) {
        if (saving) return;
        if (marked.indexOf(path) >= 0) marked = marked.filter(p => p !== path);
        else if (marked.length < maxMarked) marked = marked.concat([path]);
        else error = "Save these first: at most " + maxMarked + " at once";
    }
    function setColour(c) {
        if (slot >= 0) { const p = shownColours.slice(); p[slot] = c; paint(p); }
        else { colour = c; later.restart(); }
    }
    function save(andSet) {
        if (saving || !toSave.length) return;
        asking = false; error = "";
        if (editing && !own) { finished(""); return; }
        // "and set": the one in the preview if it is among them, else the first
        saver.toSet = andSet ? (toSave.indexOf(pack) >= 0 ? pack : toSave[0]) : "";
        saver.shown = "";
        waiting = toSave; total = waiting.length;
        saveNext();
    }
    function saveNext() {
        const p = waiting[0], c = colourings[p];
        if (!editing) picked = p;
        const cmd = editing ? [tool, "paint", p] : [tool, "keep", p];
        if (c) cmd.push("--palette", c.join(","));
        saver.job = p;
        saver.command = cmd;
        saver.running = true;
    }
    function leave() { maker.running = false; FractalZoom.snap(previewName); finished(""); }

    onPackChanged: { meta = null; FractalZoom.snap(previewName); }
    onEditingChanged: { colourings = ({}); slot = -1; asking = false; error = ""; }
    Component.onCompleted: later.restart()
    Component.onDestruction: maker.running = false

    FileView {
        path: root.pack ? root.pack + "/manifest.json" : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.meta = JSON.parse(text()); if (root.editing && root.meta.colour) root.colour = root.meta.colour; } catch (e) {} }
    }
    Timer { id: later; interval: 250; onTriggered: { if (pals.running) { restart(); return; } pals.command = [root.tool, "palettes", root.colour]; pals.running = true; } }
    Process { id: pals; stdout: StdioCollector { onStreamFinished: { try { root.palettes = JSON.parse(text); } catch (e) {} } } }
    Process {
        id: maker
        stdout: SplitParser { onRead: line => {
            if (line.indexOf("variant ") !== 0) return;
            const p = line.slice(8);
            root.variants = root.variants.concat([p]);
            if (!root.picked) root.picked = p;
        } }
        stderr: StdioCollector { id: makeErr }
        onExited: (code, status) => { if (code === 1) root.error = "Could not make them: " + makeErr.text.trim().split("\n").pop(); }
    }
    Process {
        id: saver
        property string job: ""
        property string toSet: ""
        property string shown: ""            // the saved one to pick in the library
        stdout: StdioCollector { id: saveOut }
        stderr: StdioCollector { id: saveErr }
        onExited: code => {
            if (code !== 0) { root.error = "Could not save it: " + saveErr.text.trim().split("\n").pop(); root.waiting = []; return; }    // the rest stay ticked
            const line = saveOut.text.trim().split("\n").pop();
            const out = root.editing || (line.indexOf("done ") === 0 ? line.slice(5) : "");
            if (out && (!shown || job === toSet)) shown = out;
            if (out && job === toSet) Wallpapers.set(root.monitor, out);
            root.waiting = root.waiting.slice(1);
            const more = root.waiting.length > 0;
            if (!root.editing) {             // it has left the cache folder
                root.picked = "";
                root.variants = root.variants.filter(p => p !== job);
                root.marked = root.marked.filter(p => p !== job);
            }
            if (more) Qt.callLater(root.saveNext);
            else { FractalZoom.snap(root.previewName); root.finished(shown); }
        }
    }

    // ---- left: the preview, its depth, and the variants ----
    Item {
        id: stage
        readonly property real thumbW: Math.floor(Math.min(150, (width - 40) / 6))
        // the preview gives way as ticked variants add rows under it
        readonly property int thumbRows: root.editing ? 1 : Math.ceil(Math.max(6, root.variants.length + (root.making ? 1 : 0)) / 6)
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
                Item {
                    width: frame.sw; height: frame.sh; scale: frame.k; transformOrigin: Item.TopLeft
                    layer.enabled: true; layer.smooth: true
                    layer.textureSize: Qt.size(Math.max(1, frame.width * 2), Math.max(1, frame.height * 2))
                    AsciiWall { anchors.fill: parent; pack: root.pack; screenName: root.previewName; paletteOverride: root.own }
                }
                MouseArea { anchors.fill: parent; onWheel: e => FractalZoom.move(e.angleDelta.y > 0 ? "in" : "out", root.previewName) }
            }
            T { anchors.centerIn: parent; visible: !root.pack; color: Theme.muted
                text: root.making ? (root.dive ? "Sketching deep zooms… the first takes a few seconds" : "Making variants…") : "Pick a colour and a type, then Make variants" }
            Rectangle { anchors.fill: parent; visible: root.saving; color: Theme.bg; opacity: 0.85
                T { anchors.centerIn: parent; font.weight: Font.Medium
                    text: (root.total > 1 ? "Saving " + (root.total - root.waiting.length + 1) + " of " + root.total + ": " : "") + (root.meta && root.meta.draft ? "computing the full deep zoom… (usually well under a minute)" : "saving…") } }
        }
        Row {
            id: depth
            x: frame.x; y: frame.height + 8; width: frame.width; height: 24; spacing: 10
            readonly property var range: { FractalZoom.levels; return FractalZoom.at(root.previewName); }
            T { height: 24; width: 70; font.pixelSize: 12; color: Theme.muted; text: root.meta && root.meta.kind === "zoom" ? "Depth" : "Zoom out" }
            Slider {
                width: parent.width - 80; anchors.verticalCenter: parent.verticalCenter
                readonly property bool diving: root.meta !== null && root.meta.kind === "zoom"
                from: 0; to: 1; step: 0.005
                value: { const l = FractalZoom.levels[root.previewName] || 0; const r = depth.range; return diving ? (r.lo < 0 ? Math.max(0, l / r.lo) : 0) : l / Math.max(1, Math.min(r.hi, 8)); }
                onMoved: v => FractalZoom.setTo(root.previewName, diving ? v * depth.range.lo : v * Math.min(depth.range.hi, 8))
            }
        }
        Grid {
            id: thumbs
            visible: !root.editing
            y: depth.y + depth.height + 10; anchors.horizontalCenter: parent.horizontalCenter; columns: 6; spacing: 8
            Repeater {
                model: Math.max(6, root.variants.length + (root.making ? 1 : 0))
                Rectangle {
                    id: th
                    required property int index
                    readonly property string path: root.variants[index] || ""
                    readonly property bool ticked: path !== "" && root.marked.indexOf(path) >= 0
                    width: stage.thumbW; height: Math.round(width * 9 / 16)
                    color: Theme.raised; border.width: path && path === root.picked ? 2 : 1; border.color: path && path === root.picked ? Theme.accent : Theme.line
                    Image { anchors.fill: parent; anchors.margins: 2; asynchronous: true; cache: false; source: th.path ? "file://" + th.path + "/preview.png" : ""; sourceSize.width: 320 }
                    T { anchors.centerIn: parent; visible: !th.path; text: root.making && th.index === root.variants.length ? "…" : ""; color: Theme.muted }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (th.path) root.pick(th.path) }
                    // tick it to save it with the others
                    Rectangle {
                        visible: th.path !== ""
                        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 5; width: 22; height: 22
                        color: th.ticked ? Theme.accent : Theme.surface; border.width: 2; border.color: th.ticked ? Theme.accent : Theme.fg
                        Rectangle { anchors.centerIn: parent; width: 8; height: 8; visible: th.ticked; color: Theme.accentFg }
                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.mark(th.path) }
                    }
                }
            }
        }
    }

    // ---- right: what to make, and its colours ----
    Column {
        id: controls
        anchors.right: parent.right; anchors.rightMargin: 12; y: 12; width: 330; spacing: 8
        Row {
            spacing: 6
            Btn { h: 28; text: "← Library"; onClicked: root.leave() }
            T { height: 28; text: root.editing ? "Repainting a fractal" : "New fractal"; font.weight: Font.Medium; leftPadding: 6 }
        }
        Column {
            visible: !root.editing
            width: parent.width; spacing: 6
            Flow {
                width: parent.width; spacing: 4
                Btn { h: 26; text: "Normal"; on: !root.dive; onClicked: root.dive = false }
                Btn { h: 26; text: "Deep zoom"; on: root.dive; onClicked: { root.dive = true; if (!root.kindOk(root.kind)) root.kind = ""; } }
                Item { width: 14; height: 26 }
                Btn { h: 26; visible: !root.dive; text: "Live"; on: !root.picture; onClicked: root.picture = false }
                Btn { h: 26; visible: !root.dive; text: "Picture"; on: root.picture; onClicked: root.picture = true }
            }
            Flow {
                width: parent.width; spacing: 3
                Repeater {
                    model: root.kinds
                    Btn { required property var modelData; h: 26; text: modelData[1]; on: root.kind === modelData[0]; opacity: root.kindOk(modelData[0]) ? 1 : 0.35
                        onClicked: if (root.kindOk(modelData[0])) root.kind = modelData[0] }
                }
            }
        }
        T { text: root.slot < 0 ? "Main colour" : "Colour " + (root.slot + 1) + " of the palette"; font.pixelSize: 12; font.weight: Font.Medium }
        ColourPicker {
            width: parent.width
            value: root.slot >= 0 && root.shownColours.length ? root.shownColours[root.slot] : root.colour
            onPicked: c => root.setColour(c)
        }
        T { text: "Palettes round the main colour"; color: Theme.muted; font.pixelSize: 12 }
        Repeater {
            model: root.palettes
            Row {
                id: pr
                required property var modelData
                spacing: 8; height: 22
                Row {
                    Repeater { model: pr.modelData.colours; Rectangle { required property string modelData; width: 44; height: 22; color: modelData } }
                }
                Btn { h: 22; text: pr.modelData.name; on: root.own !== null && root.own.join() === pr.modelData.colours.join(); opacity: !root.pack || root.paintable ? 1 : 0.35
                    onClicked: if (root.paintable) { root.paint(pr.modelData.colours); root.slot = -1; } }
            }
        }
        T { visible: root.shownColours.length > 0; text: "This fractal's colours — click one to change it"; color: Theme.muted; font.pixelSize: 12 }
        Row {
            visible: root.shownColours.length > 0
            spacing: 4
            Repeater {
                model: root.shownColours.length
                Rectangle {
                    id: sl
                    required property int index
                    width: 44; height: 30; color: root.shownColours[index] || "#000000"
                    border.width: root.slot === index ? 2 : 1; border.color: root.slot === index ? Theme.fg : Theme.line
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: root.paintable
                        onClicked: root.slot = root.slot === sl.index ? -1 : sl.index }
                }
            }
            Btn { h: 30; visible: root.own !== null; text: "Undo"; onClicked: { root.paint(null); root.slot = -1; } }
        }
        T { visible: root.meta !== null && !root.paintable; width: parent.width; wrapMode: Text.WordWrap; color: Theme.muted; font.pixelSize: 11
            text: "A picture's colours are fixed when it is made: change the main colour and make new variants." }
        Row {
            spacing: 8
            Btn { h: 34; visible: !root.editing; text: root.making ? "Stop" : root.variants.length ? "Six more" : "Make variants"; on: !root.pack
                onClicked: { if (root.making) maker.running = false; else root.generate(); } }
            Btn { h: 34; visible: root.pack !== "" && !root.saving; text: root.marked.length > 1 ? "Done (" + root.marked.length + ")" : "Done"; on: true; onClicked: { maker.running = false; root.asking = true; } }
        }
        Row {
            visible: !root.editing && root.variants.length > 0
            spacing: 8
            Btn { h: 28; text: "Tick all"; onClicked: root.marked = root.variants.slice(0, root.maxMarked) }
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
                T { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 15; font.weight: Font.Medium; text: root.editing ? "Save the new colours?" : root.toSave.length > 1 ? "Save these " + root.toSave.length + " fractals?" : "Save this fractal?" }
                T { anchors.horizontalCenter: parent.horizontalCenter; visible: root.meta !== null && root.meta.draft === true; color: Theme.muted; font.pixelSize: 12
                    text: root.toSave.length > 1 ? "These are rough sketches: saving computes each fully, one after another." : "The preview is a rough sketch: saving computes it fully." }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
                    Btn { h: 32; text: "Save"; on: true; onClicked: root.save(false) }
                    Btn { h: 32; text: (root.toSave.length > 1 ? "Save, set the shown one on " : "Save and set on ") + root.monitor; onClicked: root.save(true) }
                    Btn { h: 32; text: "Not yet"; onClicked: root.asking = false }
                    Btn { h: 32; text: "Don't save"; onClicked: { root.asking = false; root.leave(); } }
                }
            }
        }
    }
}
