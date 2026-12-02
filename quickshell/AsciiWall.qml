import QtQuick
import Quickshell
import Quickshell.Io

// An .asciiwall pack (made by ascii-wallpaper's asciiwall.py), drawn live by one shader. The canvas is bigger than the
// screen; it follows the desktop's pan with `parallax` (slower than the windows) and glides after every jump.
//
// A new pack is never shown half-loaded: the old one fades out, the new one's manifest and three textures load, then it fades in.
// Everything that belongs to one pack (manifest, animation clock) is thrown away together when the pack changes.
Item {
    id: root
    property string pack: ""            // folder of the pack that should show (may change at any time)
    property string screenName: ""

    // ---- loading: one pack at a time, swapped while invisible ----
    property string applied: ""         // the pack whose files are loaded now (follows `pack` after a fade-out)
    property var meta: null             // its manifest.json
    readonly property string base: "file://" + applied
    readonly property bool ready: meta !== null && glyphImg.status === Image.Ready && colourImg.status === Image.Ready && atlasImg.status === Image.Ready
    opacity: ready && pack === applied ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }

    onPackChanged: {
        if (pack === applied) swapTimer.stop();     // changed back before the fade-out ended: the loaded pack just fades back in
        else if (applied === "") swap();            // nothing showing: load at once
        else swapTimer.restart();                   // fade the old one out (opacity is 0 as soon as pack != applied), then swap
    }
    Timer { id: swapTimer; interval: 460; onTriggered: root.swap() }
    function swap() {
        if (root.pack === root.applied) return;     // (the manifest would not reload for an unchanged path)
        root.meta = null;
        root.applied = root.pack;
        root.t0 = Date.now();
        root.frame = 0;
    }
    Component.onCompleted: { panX = view.x; panY = view.y; if (pack) swap(); }

    FileView {
        path: root.applied ? root.applied + "/manifest.json" : ""
        printErrors: false
        onLoaded: {
            try { const m = JSON.parse(text()); root.meta = m && m.cols > 0 && m.rows > 0 && m.glyphs > 0 ? m : null; } catch (e) { root.meta = null; }
        }
    }
    // cache: true, so both monitors showing the same pack decode its images once and share one GPU texture each
    Image { id: glyphImg;  visible: false; asynchronous: true; smooth: false; source: root.meta ? root.base + "/glyphs.png" : "" }
    Image { id: colourImg; visible: false; asynchronous: true; smooth: false; source: root.meta ? root.base + "/colours.png" : "" }
    Image { id: atlasImg;  visible: false; asynchronous: true; smooth: true;  source: root.meta ? root.base + "/atlas.png" : "" }

    // ---- the view, smoothed ----
    // The daemon's offset jumps at once while the windows glide, so the wallpaper glides too: every frame it moves a share of the
    // way to the target (an exponential ease-out, about the windows' glide, independent of the frame rate). Not a Behavior: that
    // restarted with each update of a drag and dropped about 1 frame in 12. Dragging follows tighter.
    readonly property var view: Pan.of(root.screenName)
    // plain values, set once at the start: as bindings (`: view.x`) they followed the daemon at once and only glided by an accident of the order bindings update in
    property real panX: 0
    property real panY: 0
    property real zoom: view.zoom
    readonly property real tau: Pan.streaming ? 0.035 : 0.075   // seconds
    readonly property bool still: panX === view.x && panY === view.y
    FrameAnimation {
        running: root.ready && !root.still
        onTriggered: {
            const k = 1 - Math.exp(-Math.min(frameTime, 0.05) / root.tau);   // a long hitch must not jump the picture
            const ox = root.panX, oy = root.panY;
            root.panX = Math.abs(root.view.x - root.panX) < 0.05 ? root.view.x : root.panX + (root.view.x - root.panX) * k;
            root.panY = Math.abs(root.view.y - root.panY) < 0.05 ? root.view.y : root.panY + (root.view.y - root.panY) * k;
            root.offX = root.soften(root.offX, (root.panX - ox) * root.par, root.room(root.canvasW, root.width));
            root.offY = root.soften(root.offY, (root.panY - oy) * root.par, root.room(root.canvasH, root.height));
        }
    }
    Behavior on zoom { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    // ---- animation ----
    // Frames are stacked down the glyph texture. The frame comes from the clock, not from counting ticks, so a late tick never
    // slows the animation, and it is reset with the pack (a stale frame number from the last pack was reading past the texture).
    property double t0: 0
    property int frame: 0
    readonly property int frames: meta ? Math.max(1, meta.frames) : 1
    Timer {
        running: root.ready && root.frames > 1 && root.opacity > 0
        interval: Math.max(8, 500 / Math.max(1, root.meta ? root.meta.fps : 1))   // twice per frame, so a change is never late by more than half
        repeat: true
        onTriggered: {
            const f = Math.floor((Date.now() - root.t0) / 1000 * root.meta.fps) % root.frames;
            if (f !== root.frame) root.frame = f;      // an unchanged value costs no redraw
        }
    }

    // ---- geometry ----
    readonly property real cw: meta ? meta.cell[0] : 6
    readonly property real ch: meta ? meta.cell[1] : 12
    readonly property real canvasW: meta ? meta.cols * cw : 1
    readonly property real canvasH: meta ? meta.rows * ch : 1
    // at least as big as the screen needs, and a little bigger when zoomed in (Super+scroll)
    readonly property real cover: Math.max(1, width / canvasW, height / canvasH)
    readonly property real zoomK: 0.3
    readonly property real scale: cover * (1 + (zoom - 1) * zoomK)
    readonly property real par: meta && meta.parallax !== undefined ? meta.parallax : 0.25
    // What happens at the picture's edge (manifest `edge`):
    //   soft (default): the wallpaper slows down towards the edge and never reaches it, so no second copy ever shows
    //   clamp: it stops dead at the edge   wrap: it tiles (art that repeats)   mirror: it is mirrored past the edge
    readonly property string edge: meta && meta.edge ? meta.edge : "soft"
    readonly property real edgeMode: edge === "mirror" ? 1 : edge === "wrap" ? 2 : 0
    // How far the middle may move from the canvas middle before the picture's edge is on screen
    function room(canvasSize, screenSize) { return Math.max(0, canvasSize / 2 - screenSize / root.scale / 2); }
    // Soft edge, one way only: moving towards the edge the picture slows down (1 - (distance/room)^2, which is the slope of room*tanh,
    // and 0 at the edge, so it never gets there); moving back it follows at full speed at once. That is why this is a state that
    // is fed the pan's changes and not a function of the pan.
    function soften(off, d, room) {
        if (room <= 0) return 0;
        const p = Math.min(1, Math.abs(off) / room);
        const f = d * off > 0 ? 1 - p * p : 1;
        return Math.max(-room, Math.min(room, off + d * f));
    }
    property real offX: 0
    property real offY: 0
    // Where `off` belongs once the pan stands still: the symmetric curve of the pan (0 at home). Without this the one-way slowdown left the
    // wallpaper off centre after a trip to the edge and back (Super+H). It settles there slowly, so nothing visibly jumps.
    function rest(pan, room) { return room > 0 ? room * Math.tanh(pan * root.par / room) : 0; }
    readonly property real restX: rest(panX, room(canvasW, width))
    readonly property real restY: rest(panY, room(canvasH, height))
    readonly property bool settling: edge === "soft" && (Math.abs(offX - restX) > 0.05 || Math.abs(offY - restY) > 0.05)
    FrameAnimation {
        running: root.ready && root.still && root.settling
        onTriggered: {
            const k = 1 - Math.exp(-Math.min(frameTime, 0.05) / 0.3);
            root.offX += (root.restX - root.offX) * k;
            root.offY += (root.restY - root.offY) * k;
        }
    }
    onMetaChanged: { offX = 0; offY = 0; if (meta) { offX = soften(0, panX * par, room(canvasW, width)); offY = soften(0, panY * par, room(canvasH, height)); } }
    // canvas pixel under the middle of the window: the canvas middle plus the pan times the parallax (soft: plus `off`, see above)
    function middle(canvasSize, screenSize, pan, off) {
        const room = root.room(canvasSize, screenSize);
        if (edge === "mirror" || edge === "wrap") return canvasSize / 2 + pan * root.par;
        if (edge === "clamp") return canvasSize / 2 + Math.max(-room, Math.min(room, pan * root.par));
        return canvasSize / 2 + Math.max(-room, Math.min(room, off));
    }
    // whole pixels when still (sharp glyphs), exact while moving (no 1 px steps in the slow tail)
    readonly property vector2d offsetNow: Qt.vector2d(
        root.still && !root.settling ? Math.round(middle(canvasW, width, panX, offX)) : middle(canvasW, width, panX, offX),
        root.still && !root.settling ? Math.round(middle(canvasH, height, panY, offY)) : middle(canvasH, height, panY, offY))

    // ---- debugging: HC_ASCII_DEBUG=1 logs a blocked QML thread (a 16 ms timer ran late) and frames that came late while moving ----
    readonly property bool debug: Quickshell.env("HC_ASCII_DEBUG") === "1"
    property double lastSwap: 0
    property double lastBeat: 0
    property bool wasMoving: false
    function where() {
        return "pan=" + Math.round(root.panX) + "," + Math.round(root.panY) + " cell=" + Math.floor(root.middle(root.canvasW, root.width, root.panX, root.offX) / root.cw) + "," + Math.floor(root.middle(root.canvasH, root.height, root.panY, root.offY) / root.ch)
            + " frame=" + root.frame + " streaming=" + Pan.streaming;
    }
    Timer {
        running: root.debug; interval: 16; repeat: true
        onTriggered: {
            const t = Date.now();
            if (root.lastBeat && t - root.lastBeat > 60) console.log("ASCII-STALL thread blocked " + (t - root.lastBeat) + "ms " + root.where());
            root.lastBeat = t;
        }
    }
    Connections {
        target: root.debug ? root.Window.window : null
        function onFrameSwapped() {
            const t = Date.now(), dt = t - root.lastSwap;
            if (root.lastSwap && root.wasMoving && !root.still && dt > 40 && dt < 1000) console.log("ASCII-GAP frame " + dt + "ms late " + root.where());
            root.lastSwap = t;
            root.wasMoving = !root.still;
        }
    }

    // ---- drawing: every pixel looks up its cell, the cell's character and its colour (three texture reads, no image of the canvas).
    // Nothing is drawn, and nothing re-rendered, while the picture stands still and no animation runs. ----
    ShaderEffect {
        anchors.fill: parent
        visible: root.ready
        property variant glyphs: glyphImg
        property variant colours: colourImg
        property variant atlas: atlasImg
        property vector2d screenPx: Qt.vector2d(width, height)
        property vector2d grid: Qt.vector2d(root.meta ? root.meta.cols : 1, root.meta ? root.meta.rows : 1)
        property vector2d cellPx: Qt.vector2d(root.cw, root.ch)
        property vector2d tilePx: Qt.vector2d(root.meta ? root.meta.tile[0] : 1, root.meta ? root.meta.tile[1] : 1)
        property vector2d offsetPx: root.offsetNow
        property real scale: root.scale
        property real tiles: root.meta ? root.meta.glyphs : 1
        property real frame: root.frame
        property real frames: root.frames
        property real edge: root.edgeMode
        property real gain: root.meta && root.meta.gain ? root.meta.gain : 1.7
        property color bg: root.meta ? root.meta.background : "#000000"
        fragmentShader: Qt.resolvedUrl("shaders/ascii.frag.qsb")
    }
}
