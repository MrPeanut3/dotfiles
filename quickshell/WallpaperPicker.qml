import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// The wallpaper picker (Super+W): floats under the bar's middle. Rounded thumbnails of ~/Pictures/Wallpapers
// (the picked one lifts and gets an accent ring; the wheel scrolls), and the 5 colours it will make.
// A double click or Enter sets it on this monitor. A switch at the top (or Tab) flips between Normal (images) and ASCII (the
// .asciiwall packs) and Garden (a live flower and its settings, GardenTab.qml); in ASCII, "Convert image" lists the images and turns the picked one into a pack (bin/hc-ascii).
PanelWindow {
    id: win
    screen: Shell.targetScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hc-wallpaper-picker"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true }
    margins.top: Theme.top
    readonly property int tw: 288
    readonly property int th: 162
    readonly property int cols: 3
    readonly property int rows: 2
    implicitWidth: cols * tw + (cols + 1) * 16 + 2 * Theme.outlineW
    implicitHeight: 44 + rows * (th + 16) + 4 + 110 + 2 * Theme.outlineW
    color: "transparent"

    HyprlandFocusGrab { active: true; windows: Shell.grabWindows(win); onCleared: Shell.close() }

    property var files: []              // everything found: images and .asciiwall packs
    property bool ascii: false          // the switch: ASCII packs instead of images
    property bool garden: false         // the switch's third place: a live flower
    property bool converting: false     // in ASCII: choosing an image to convert
    property string busy: ""            // what hc-ascii is working on now ("" = idle)
    property string busyText: ""
    property string staged: ""          // a pack just made, waiting in the cache folder for Keep or Delete
    property var stagedMeta: null       // the staged pack's manifest (which family Random picked)
    FileView {
        path: win.staged ? win.staged + "/manifest.json" : ""
        printErrors: false
        onLoaded: { try { win.stagedMeta = JSON.parse(text()); } catch (e) { win.stagedMeta = null; } }
        onPathChanged: win.stagedMeta = null
    }
    property string stagedKind: ""      // "fractal" or "convert" (what made it)
    property bool acting: false         // keep / delete running
    property string doomed: ""          // a pack waiting for "really delete?"
    readonly property bool canDelete: ascii && !converting && !fractalMode && !staged && (shown[sel] || "").endsWith(".asciiwall")
    property string recolor: ""         // a fractal pack whose colours are being changed ("" = making a new one)
    property var fractalPacks: []       // packs that are fractals (their manifest says so): only those can be recoloured
    property int recolorRev: 0          // bumped after each change so the previews reload
    readonly property bool canRecolour: ascii && !converting && !fractalMode && !staged && fractalPacks.indexOf(shown[sel] || "") >= 0
    property bool fractalMode: false    // in ASCII: choosing the colour of a new fractal
    property bool effects: false        // the Effects page covers the grid
    property string fcol: "#3aa0ff"
    property bool fLive: true           // live: computed on the GPU, never ends; off: a picture that tiles
    property string fKind: ""           // "" = random
    property bool fDive: false          // what Super+Shift+scroll does with the new fractal: false = zooms out (normal), true = a deep zoom
    readonly property var flatKinds: ["kali", "flow", "smoke"]      // no new detail further in: no deep zoom of these
    function kindOk(k) { return fDive ? flatKinds.indexOf(k) < 0 : !fLive || k === "" || liveKinds.indexOf(k) >= 0; }
    readonly property var allKinds: ["deep", "julia", "juliapow", "mandelbrot", "multibrot", "newton", "sinejulia", "newtonsin", "kali", "flow", "smoke"]
    readonly property var liveKinds: ["formula", "deep", "julia", "juliapow", "mandelbrot", "multibrot", "newton", "sinejulia", "newtonsin", "kali", "flow", "smoke"]
    readonly property bool fcolOk: /^#[0-9a-fA-F]{6}$/.test(fcol)
    property string error: ""
    property var live: []               // the packs that animate (manifest frames > 1)
    property string pendingPick: ""     // a pack to select once the folder has been scanned again
    readonly property var shown: garden ? [] : (ascii && !converting) ? files.filter(f => f.endsWith(".asciiwall")) : files.filter(f => !f.endsWith(".asciiwall"))
    property int sel: 0
    property var palette: null    // { bg, fg, muted, accent, onAccent } of the selected image
    readonly property string current: Wallpapers.of(Shell.screenName)

    function set() {
        const f = shown[sel];
        if (!f || busy) return;
        Wallpapers.set(Shell.screenName, f);
        Shell.close();
    }
    function pickMode(m) {           // 0 Normal, 1 ASCII, 2 Garden
        if (busy || staged) return;
        garden = m === 2; ascii = m === 1; effects = false; converting = false; fractalMode = false; recolor = ""; doomed = ""; error = "";
        sel = Math.max(0, shown.indexOf(current));
    }
    function convert() {
        const f = shown[sel];
        if (!f || busy) return;
        error = "";
        busy = f.split("/").pop();
        busyText = "Converting " + busy + " to ASCII…";
        stagedKind = "convert";
        conv.command = [Quickshell.env("HOME") + "/.local/bin/hc-ascii", "convert", f, "--stage"];
        conv.running = true;
    }
    function askDelete() { if (canDelete && !busy) { doomed = shown[sel]; error = ""; } }
    function reallyDelete() {
        if (!doomed || del.running) return;
        keepSel = sel;
        del.command = [Quickshell.env("HOME") + "/.local/bin/hc-ascii", "delete", doomed];
        del.running = true;
    }
    property int keepSel: -1            // where the selection goes back to after a delete
    Process {
        id: del
        stderr: StdioCollector { id: delErr }
        onExited: code => {
            win.doomed = "";
            if (code !== 0) { win.error = "Could not delete it: " + delErr.text.trim().split("\n").pop(); win.keepSel = -1; }
            else { livescan.running = true; fracscan.running = true; scan.running = true; }
        }
    }
    function openColours() {
        if (!canRecolour || busy) return;
        recolor = shown[sel]; fractalMode = true; error = "";
    }
    function applyColour(how) {
        if (busy || !recolor || (how !== "shuffle" && !fcolOk)) return;
        error = "";
        busy = "recolour"; busyText = "Changing the colours…";
        rec.command = [Quickshell.env("HOME") + "/.local/bin/hc-ascii", "recolor", recolor, how];
        rec.running = true;
    }
    Process {
        id: rec
        stderr: StdioCollector { id: recErr }
        onExited: code => {
            win.busy = "";
            if (code !== 0) win.error = "Could not change the colours: " + recErr.text.trim().split("\n").pop();
            else { win.recolorRev++; preview.restart(); }
        }
    }
    function makeFractal() {
        if (recolor) { applyColour(fcol); return; }
        if (busy || !fcolOk) return;
        error = "";
        busy = "fractal";
        busyText = fDive ? "Computing a " + fcol + " deep zoom… (up to a couple of minutes, keep this open)" : "Making a " + (fLive ? "live " : "") + fcol + " fractal…";
        stagedKind = "fractal";
        const cmd = [Quickshell.env("HOME") + "/.local/bin/hc-ascii", "fractal", fcol, "--stage"];
        if (fDive) {
            cmd.push("--zoom");
            if (fKind) cmd.push("--kind", fKind);          // Random: any family that has depth
        } else {
            if (fLive) cmd.push("--live");
            // Random is not a family: it asks for a freshly invented formula every time (no two alike)
            cmd.push("--kind", fKind || "formula");
        }
        conv.command = cmd;
        conv.running = true;
    }
    // the preview's buttons: Keep moves the pack into the wallpapers, Delete removes it, Another deletes it and makes a new fractal
    property string finish: ""
    function end(what) {
        if (!staged || acting) return;
        finish = what; acting = true; error = "";
        fin.command = [Quickshell.env("HOME") + "/.local/bin/hc-ascii", what === "keep" ? "keep" : "discard", staged];
        fin.running = true;
    }
    Process {
        id: fin
        stdout: StdioCollector { id: finOut }
        stderr: StdioCollector { id: finErr }
        onExited: code => {
            const line = (code === 0 ? finOut.text : finErr.text).trim().split("\n").pop();
            win.acting = false;
            if (code !== 0) { win.error = "Could not " + (win.finish === "keep" ? "keep" : "delete") + " it: " + line; return; }
            win.staged = "";
            if (win.finish === "keep") {
                win.pendingPick = line.slice(5); win.fractalMode = false; win.converting = false;
                livescan.running = true; fracscan.running = true; scan.running = true;
            } else if (win.finish === "another") win.makeFractal();
        }
    }
    // closing the picker with something still waiting deletes it
    Component.onDestruction: if (staged) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hc-ascii", "discard", staged])
    // hc-ascii: the last line is "done <pack>", or the reason it failed
    Process {
        id: conv
        stdout: StdioCollector { id: convOut }
        stderr: StdioCollector { id: convErr }
        onExited: code => {
            const line = (code === 0 ? convOut.text : convErr.text).trim().split("\n").pop();
            win.busy = "";
            if (code === 0 && line.indexOf("staged ") === 0) win.staged = line.slice(7);     // made in the cache folder: show it first
            else if (code === 0 && line.indexOf("done ") === 0) { win.pendingPick = line.slice(5); win.fractalMode = false; livescan.running = true; scan.running = true; }
            else win.error = "Conversion failed: " + (line || "unknown error");
        }
    }

    // animated packs: the manifests that say more than one frame (grep lists the file; its folder is the pack)
    Process {
        id: fracscan
        running: true
        command: ["grep", "-rlE", "--include=manifest.json", "\"(live|fractal)\":", Wallpapers.dir]
        stdout: StdioCollector { onStreamFinished: win.fractalPacks = text.split("\n").filter(l => l).map(l => l.replace(/\/manifest\.json$/, "")) }
    }
    Process {
        id: livescan
        running: true
        command: ["grep", "-rlE", "--include=manifest.json", "\"(frames\": *([2-9]|[0-9]{2,})|live\":)", Wallpapers.dir]
        stdout: StdioCollector { onStreamFinished: win.live = text.split("\n").filter(l => l).map(l => l.replace(/\/manifest\.json$/, "")) }
    }
    Process {
        id: scan
        running: true
        // images, and ASCII wallpaper packs (folders ending in .asciiwall, not looked into)
        command: ["sh", "-c", "find -L \"$1\" -maxdepth 2 \\( -type d -iname '*.asciiwall' -print -prune \\) -o \\( -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) -print \\) | sort", "sh", Wallpapers.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                const first = win.files.length === 0;
                win.files = text.split("\n").filter(l => l);
                if (win.pendingPick) {           // a pack was just made: show the ASCII list with it picked
                    win.ascii = true; win.converting = false;
                    win.sel = Math.max(0, win.shown.indexOf(win.pendingPick));
                    win.pendingPick = "";
                } else if (win.keepSel >= 0) {
                    win.sel = Math.max(0, Math.min(win.keepSel, win.shown.length - 1));
                    win.keepSel = -1;
                } else if (first) {              // opened: start in the mode of the wallpaper that is set now
                    win.ascii = win.current.endsWith(".asciiwall");
                    win.garden = win.current.endsWith(".garden");
                    win.sel = Math.max(0, win.shown.indexOf(win.current));
                }
            }
        }
    }

    // the palette the selected image will make (same steps as bin/hc-wallpaper, without applying it)
    onSelChanged: preview.restart()
    onStagedChanged: preview.restart()
    onShownChanged: preview.restart()
    Timer { id: preview; interval: 150; onTriggered: { const f = win.staged || win.shown[win.sel]; if (f) { pal.command = [Quickshell.env("HOME") + "/.local/bin/hc-palette", f.endsWith(".asciiwall") ? f + "/source.png" : f]; pal.running = true; } } }
    Process {
        id: pal
        stdout: StdioCollector {
            onStreamFinished: { try { win.palette = JSON.parse(text); } catch (e) { win.palette = null; } }
        }
    }

    Panel {
        anchors.fill: parent
        inset: 0
        focus: true
        Keys.onPressed: e => {
            const n = win.shown.length;
            if (win.effects) { if (e.key === Qt.Key_Escape) win.effects = false; return; }
            if (win.doomed) { if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.reallyDelete(); else if (e.key === Qt.Key_Escape) win.doomed = ""; return; }
            if (win.canDelete && e.key === Qt.Key_Delete) { win.askDelete(); return; }
            if (win.staged) { if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.end("keep"); else if (e.key === Qt.Key_Escape || e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) win.end("discard"); return; }
            if (win.garden) {
                if (e.key === Qt.Key_Escape) Shell.close();
                else if (e.key === Qt.Key_Tab) win.pickMode(0);
                else if (e.key === Qt.Key_Backtab) win.pickMode(1);
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (gardenLoader.item) gardenLoader.item.apply(); }
                return;
            }
            if (e.key === Qt.Key_Escape) { if ((win.converting || win.fractalMode) && !win.busy) { win.converting = false; win.fractalMode = false; win.recolor = ""; } else Shell.close(); }
            else if (e.key === Qt.Key_C && !win.fractalMode) win.openColours();
            else if (e.key === Qt.Key_Tab) win.pickMode(win.ascii ? 2 : 1);
            else if (e.key === Qt.Key_Backtab) win.pickMode(win.ascii ? 0 : 2);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (win.fractalMode) win.makeFractal(); else if (win.converting) win.convert(); else win.set(); }
            else if (e.key === Qt.Key_Right) win.sel = Math.min(n - 1, win.sel + 1);
            else if (e.key === Qt.Key_Left) win.sel = Math.max(0, win.sel - 1);
            else if (e.key === Qt.Key_Down) win.sel = Math.min(n - 1, win.sel + win.cols);
            else if (e.key === Qt.Key_Up) win.sel = Math.max(0, win.sel - win.cols);
        }

        T { x: 18; height: 52; text: "Wallpaper"; font.pixelSize: 16; font.weight: Font.Medium }
        // Normal | ASCII
        Row {
            x: 116; y: 11; spacing: 4
            Btn { text: "Normal"; on: !win.ascii && !win.garden; onClicked: win.pickMode(0) }
            Btn { text: "ASCII"; on: win.ascii; onClicked: win.pickMode(1) }
            Btn { text: "Garden"; on: win.garden; onClicked: win.pickMode(2) }
        }
        T { x: 340; height: 52; text: Shell.screenName; color: Theme.muted; font.pixelSize: 12 }
        Row { visible: !win.garden && !win.converting && !win.fractalMode && !win.staged && !win.doomed; anchors.right: parent.right; anchors.rightMargin: 100; y: 11; spacing: 6
            Btn { visible: !win.effects && win.canRecolour; text: "Colours"; onClicked: win.openColours() }
            Btn { visible: !win.effects && win.ascii; text: "Convert image"; onClicked: { if (!win.busy) { win.converting = true; win.error = ""; win.sel = 0; } } }
            Btn { visible: !win.effects && win.ascii; text: "Fractal"; onClicked: { if (!win.busy) { win.recolor = ""; win.fractalMode = true; win.error = ""; } } }
            Btn { visible: !win.effects && win.canDelete; text: "Delete"; onClicked: win.askDelete() }
            Btn { text: "Effects"; on: win.effects; onClicked: { if (!win.busy) win.effects = !win.effects; } }
        }
        T { visible: (win.converting || win.fractalMode) && !win.staged; anchors.right: parent.right; anchors.rightMargin: 100; height: 52; font.pixelSize: 12; color: Theme.accent
            text: win.recolor ? "New colours, same fractal" : win.fractalMode ? "Pick the fractal's colour" : "Pick the image to convert" }
        T { visible: win.staged !== ""; anchors.right: parent.right; anchors.rightMargin: 100; height: 52; font.pixelSize: 12; color: Theme.accent
            text: "Preview: keep it?" }
        T { anchors.right: parent.right; anchors.rightMargin: 18; height: 52; font.pixelSize: 12; color: Theme.muted
            text: win.fractalMode || win.staged || win.garden || win.effects ? "" : win.shown.length ? (win.sel + 1) + " of " + win.shown.length : win.ascii && !win.converting ? "No ASCII wallpapers yet" : "No images" }

        // every image, 3 across; 2 rows show at once, the wheel scrolls (one row per notch)
        GridView {
            id: grid
            x: 8; y: 44
            width: win.cols * (win.tw + 16); height: win.rows * (win.th + 16)
            cellWidth: win.tw + 16; cellHeight: win.th + 16
            model: win.shown
            currentIndex: win.sel
            interactive: false
            clip: true
            onCurrentIndexChanged: if (!wheel.scrolling) positionViewAtIndex(currentIndex, GridView.Contain)
            onCountChanged: positionViewAtIndex(currentIndex, GridView.Contain)
            WheelScroll { id: wheel; view: grid; step: grid.cellHeight }
            delegate: Item {
                id: t
                required property string modelData
                required property int index
                readonly property bool on: t.index === win.sel
                width: grid.cellWidth; height: grid.cellHeight
                Item {
                    x: 8; y: 8; width: win.tw; height: win.th
                    scale: t.on ? 1.03 : m.containsMouse ? 1.015 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.med; easing.type: Easing.OutBack } }
                    Rectangle {
                        anchors.fill: parent; anchors.margins: -4; radius: Theme.radiusSm
                        color: "transparent"; border.width: 2.5; border.color: Theme.accent
                        opacity: t.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                    }
                    Rectangle { anchors.fill: parent; radius: Theme.radiusSm; color: Theme.raised }
                    RoundImage { anchors.fill: parent; source: "file://" + t.modelData + (t.modelData.endsWith(".asciiwall") ? "/preview.png?" + win.recolorRev : ""); sourceSize: Qt.size(win.tw * 2, win.th * 2) }
                    // animated packs are marked
                    Rectangle {
                        visible: win.live.indexOf(t.modelData) >= 0
                        x: 8; y: 8; width: tag.width + 25; height: 22; color: Theme.surface; border.width: 1; border.color: Theme.line
                        Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: Theme.accent }
                        T { id: tag; x: 19; anchors.verticalCenter: parent.verticalCenter; text: "LIVE"; font.pixelSize: 11; color: Theme.fg }
                    }
                    // a click picks it (the colours below update), a double click sets it
                    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: win.sel = t.index; onDoubleClicked: { win.sel = t.index; if (win.converting) win.convert(); else win.set(); } }
                }
            }
        }
        // a thin scroll indicator on the right while there's more than fits
        Rectangle {
            visible: grid.contentHeight > grid.height
            x: parent.width - 6; y: grid.y + 8 + (grid.height - 16 - height) * (grid.contentY - grid.originY) / Math.max(1, grid.contentHeight - grid.height)
            width: 3; radius: 0; color: Theme.line
            height: Math.max(24, (grid.height - 16) * grid.height / Math.max(1, grid.contentHeight))
        }

        // the fractal's colour: swatches and a hex field (covers the grid)
        Rectangle {
            visible: win.fractalMode
            x: 8; y: 44; width: grid.width; height: grid.height; color: Theme.bg
            T { x: 16; y: 12; height: 22; text: win.recolor ? "Pick the main colour: the palette is made from it, the fractal does not change" : "A fractal in the colour you pick. Random invents a new one every time"; font.pixelSize: 13; font.weight: Font.Medium }
            Grid {
                x: 16; y: 44; columns: 6; spacing: 10
                Repeater {
                    model: ["#ff4d4d", "#ff8a3d", "#ffc83d", "#8bd450", "#34d399", "#2dd4d4", "#3aa0ff", "#6366f1", "#a855f7", "#ec4899", "#f5f5f5", "#9ca3af"]
                    Item {
                        id: sw2
                        required property string modelData
                        width: 56; height: 56
                        Rectangle { anchors.fill: parent; radius: Theme.radiusSm; color: sw2.modelData
                            border.width: win.fcol.toLowerCase() === sw2.modelData ? 3 : 1; border.color: win.fcol.toLowerCase() === sw2.modelData ? Theme.accent : Theme.line }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.fcol = sw2.modelData; onDoubleClicked: { win.fcol = sw2.modelData; win.makeFractal(); } }
                    }
                }
            }
            Row {
                x: 16; y: 176; spacing: 12
                Rectangle { width: 44; height: 36; radius: Theme.radiusSm; color: win.fcolOk ? win.fcol : Theme.raised; border.width: 1; border.color: Theme.line }
                Rectangle { width: 130; height: 36; radius: Theme.radiusSm; color: Theme.raised; border.width: 1; border.color: hex.activeFocus ? Theme.accent : Theme.line
                    TextInput { id: hex; anchors.fill: parent; anchors.margins: 8; verticalAlignment: TextInput.AlignVCenter
                        text: win.fcol; color: Theme.fg; selectionColor: Theme.accent; font.pixelSize: 14; maximumLength: 7; selectByMouse: true
                        onTextEdited: win.fcol = text.charAt(0) === "#" ? text : "#" + text
                        onAccepted: win.makeFractal()
                        Keys.onEscapePressed: { hex.focus = false; win.fractalMode = false; win.recolor = ""; } }
                }
                Btn { y: 3; text: win.recolor ? "Apply colour" : "Make fractal"; on: win.fcolOk; onClicked: win.makeFractal() }
                Btn { y: 3; visible: win.recolor !== ""; text: "Shuffle"; onClicked: win.applyColour("shuffle") }
                T { height: 36; text: win.fcolOk ? "" : "use #rrggbb"; color: Theme.muted; font.pixelSize: 12 }
            }
            // a normal fractal or a deep zoom; for a normal one: live (never ends, computed as you pan) or a picture, and which fractal
            Row {
                visible: !win.recolor
                x: 16; y: 224; spacing: 6
                T { height: 30; text: "Zoom"; color: Theme.muted; font.pixelSize: 12; width: 40 }
                Btn { text: "Normal"; on: !win.fDive; onClicked: win.fDive = false }
                Btn { text: "Deep zoom"; on: win.fDive; onClicked: { win.fDive = true; if (win.flatKinds.indexOf(win.fKind) >= 0) win.fKind = ""; } }
            }
            T {
                visible: !win.recolor && win.fDive
                x: 16; y: 266; width: parent.width - 32; wrapMode: Text.WordWrap; color: Theme.muted; font.pixelSize: 12
                text: "Super+Shift+scroll up dives in, down comes back out. Mandelbrot and Multibrot go deepest and take a minute or two; the rest take seconds."
            }
            Row {
                visible: !win.recolor && !win.fDive
                x: 16; y: 262; spacing: 6
                T { height: 30; text: "Type"; color: Theme.muted; font.pixelSize: 12; width: 40 }
                Btn { text: "Live · never ends"; on: win.fLive; onClicked: { win.fLive = !win.fLive; if (win.fLive && win.fKind && win.liveKinds.indexOf(win.fKind) < 0) win.fKind = ""; } }
                Btn { text: "Picture"; on: !win.fLive; onClicked: win.fLive = false }
            }
            // while recolouring: the pack as it looks now
            Image {
                visible: win.recolor !== ""
                x: parent.width - width - 16; y: 44; width: 384; height: 216; cache: false; asynchronous: true
                source: win.recolor ? "file://" + win.recolor + "/preview.png?" + win.recolorRev : ""
            }
            Item {
                visible: !win.recolor
                x: 16; y: 300; width: parent.width - 32; height: 80
                T { height: 28; text: "Fractal"; color: Theme.muted; font.pixelSize: 12; width: 46 }
                Flow {
                    x: 46; width: parent.width - 46; spacing: 6
                    Repeater {
                        model: [["", "Random"], ["deep", "Spirals"], ["julia", "Julia"], ["juliapow", "Julia n"], ["mandelbrot", "Mandelbrot"], ["multibrot", "Multibrot"], ["newton", "Newton"],
                                ["sinejulia", "Sine"], ["newtonsin", "Newton sine"], ["kali", "Kali"], ["flow", "Flow"], ["smoke", "Smoke"]]
                        Btn {
                            required property var modelData
                            readonly property bool ok: win.kindOk(modelData[0])
                            h: 28; text: modelData[1]; on: win.fKind === modelData[0]; opacity: ok ? 1 : 0.35
                            onClicked: { if (ok) win.fKind = modelData[0]; }
                        }
                    }
                }
            }
        }
        // the new pack, waiting for a decision (it is in the cache folder, not in the wallpapers yet)
        Rectangle {
            visible: win.staged !== ""
            x: 8; y: 44; width: grid.width; height: grid.height; color: Theme.bg
            MouseArea { anchors.fill: parent }
            Image { id: pv; x: 16; y: 12; height: parent.height - 24; width: height * 16 / 9; fillMode: Image.PreserveAspectFit; cache: false; asynchronous: true
                source: win.staged ? "file://" + win.staged + "/preview.png" : "" }
            Column {
                x: pv.x + pv.width + 24; y: 12; spacing: 10; width: parent.width - x - 16
                T { text: win.stagedKind === "fractal" && win.stagedMeta && win.stagedMeta.kind === "zoom" ? "A new deep zoom" + (win.stagedMeta.fractal ? ": " + (win.stagedMeta.fractal === "deep" ? "spirals" : win.stagedMeta.fractal === "formula" ? "random formula" : win.stagedMeta.fractal) : "") : win.stagedKind === "fractal" ? "A new " + (win.stagedMeta && win.stagedMeta.live ? "live " : "") + (win.stagedMeta ? ((win.stagedMeta.kind || win.stagedMeta.fractal || "") === "formula" ? "random formula" : (win.stagedMeta.kind || win.stagedMeta.fractal || "")) : "") + " fractal" : "Converted"; font.pixelSize: 14; font.weight: Font.Medium }
                T { width: parent.width; wrapMode: Text.WordWrap; color: Theme.muted; font.pixelSize: 12
                    text: "This is about a third of the wallpaper, as it will look on screen. It is not saved to your wallpapers until you keep it." }
                // the palette made round the colour you picked
                Row {
                    visible: !!(win.stagedMeta && win.stagedMeta.palette); spacing: 0
                    Repeater { model: win.stagedMeta && win.stagedMeta.palette ? win.stagedMeta.palette : []
                        Rectangle { required property string modelData; width: 40; height: 28; color: modelData } }
                }
                Item { width: 1; height: 8 }
                Btn { text: "Keep"; on: true; onClicked: win.end("keep") }
                Btn { visible: win.stagedKind === "fractal"; text: "Another one"; onClicked: win.end("another") }
                Btn { text: "Delete"; onClicked: win.end("discard") }
            }
        }
        // really delete?
        Rectangle {
            visible: win.doomed !== ""
            x: 8; y: 44; width: grid.width; height: grid.height; color: Theme.bg; opacity: 0.97
            MouseArea { anchors.fill: parent; hoverEnabled: true }
            Image { id: dp; anchors.horizontalCenter: parent.horizontalCenter; y: 24; width: 320; height: 180; cache: false; asynchronous: true
                source: win.doomed ? "file://" + win.doomed + "/preview.png" : "" }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: dp.y + dp.height + 16; text: "Delete this wallpaper?"; font.pixelSize: 15; font.weight: Font.Medium }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: dp.y + dp.height + 42; color: Theme.muted; font.pixelSize: 12
                text: (win.doomed === win.current ? "It is on this screen now: another one takes its place. " : "") + "It goes to the trash." }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; y: dp.y + dp.height + 72; spacing: 10
                Btn { text: "Delete"; on: true; onClicked: win.reallyDelete() }
                Btn { text: "Cancel"; onClicked: win.doomed = "" }
            }
        }
        Rectangle {
            visible: win.effects
            x: 8; y: 44; width: grid.width; height: grid.height; color: Theme.bg
            MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: {} }
            EffectsPage { x: 24; y: 12; width: parent.width - 48 }
        }
        // converting: the grid is covered while hc-ascii works (a few seconds)
        Rectangle {
            visible: win.busy !== ""
            x: 8; y: 44; width: grid.width; height: grid.height; color: Theme.bg; opacity: 0.88
            MouseArea { anchors.fill: parent; hoverEnabled: true }
            T { anchors.centerIn: parent; text: win.busyText; font.pixelSize: 14; font.weight: Font.Medium }
            Rectangle { id: track; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height / 2 + 24; width: 220; height: 3; color: Theme.line
                Rectangle { id: slug; width: 60; height: 3; color: Theme.accent
                    SequentialAnimation on x { running: win.busy !== ""; loops: Animation.Infinite
                        NumberAnimation { from: 0; to: track.width - slug.width; duration: 700; easing.type: Easing.InOutQuad }
                        NumberAnimation { from: track.width - slug.width; to: 0; duration: 700; easing.type: Easing.InOutQuad } } } }
        }
        T { visible: win.error !== ""; x: 18; y: 44 + win.rows * (win.th + 16) - 20; width: parent.width - 36; elide: Text.ElideRight
            text: win.error; color: Theme.accent; font.pixelSize: 12 }

        // Garden covers everything under the header: it has no thumbnails and no colour strip
        Loader {
            id: gardenLoader
            x: 8; y: 44; width: grid.width; height: parent.height - 52
            active: win.garden
            sourceComponent: GardenTab { current: win.current }
        }
        Item {
            visible: !win.garden
            y: 44 + win.rows * (win.th + 16) + 4
            width: parent.width; height: 110
            Rule { x: 16; width: parent.width - 32 }
            T { x: 18; y: 10; height: 24; text: "Colours it makes"; font.pixelSize: 12; font.weight: Font.Medium }
            T { anchors.right: parent.right; anchors.rightMargin: 18; y: 10; height: 24; font.pixelSize: 12; color: Theme.muted
                text: win.effects ? "Changes apply at once · Esc goes back" : win.doomed ? "Enter deletes it · Esc cancels" : win.staged ? "Enter keeps it · Esc deletes it" : win.recolor ? "Apply colour (or Enter) · Shuffle: another palette of the same colour · Esc goes back" : win.fractalMode ? "Pick a colour, then Make fractal (or Enter) · Esc goes back" : win.converting ? "Double-click or Enter converts it · Esc goes back" : "Double-click or Enter to set · Tab: Normal / ASCII" }
            Row {
                x: 16; y: 40; spacing: 8
                Repeater {
                    model: [["bg", "Background"], ["fg", "Text"], ["muted", "Muted"], ["accent", "Accent"], ["onAccent", "On accent"]]
                    Item {
                        id: sw
                        required property var modelData
                        width: (win.width - 32 - 4 * 8) / 5; height: 60
                        Rectangle { width: parent.width; height: 36; radius: Theme.radiusSm; border.width: 1; border.color: Theme.line
                            color: win.palette ? win.palette[sw.modelData[0]] : Theme.bg
                            Behavior on color { ColorAnimation { duration: Theme.med } } }
                        T { y: 40; height: 16; text: sw.modelData[1]; font.pixelSize: 11; color: Theme.muted }
                    }
                }
            }
        }
    }
}
