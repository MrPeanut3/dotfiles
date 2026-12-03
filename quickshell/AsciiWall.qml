import QtQuick
import QtQuick.Shapes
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
    property bool saver: false          // the screen saver's copy: no panning or mouse, it dives into the fractal instead
    property var paletteOverride: null  // five colours to try on a live fractal (Wallpaper Studio's generator)

    // ---- loading: one pack at a time, swapped while invisible ----
    property string applied: ""         // the pack whose files are loaded now (follows `pack` after a fade-out)
    property var meta: null             // its manifest.json
    readonly property string base: "file://" + applied
    readonly property string rev: meta && meta.rev ? "?" + meta.rev : ""     // a rewritten picture pack must not come from the image cache
    // a live pack ("live": "fractal") has no picture: the fractal is computed on the GPU (see below); a baked one has glyphs.png + colours.png
    readonly property bool live: meta !== null && meta.live === "fractal"
    // a deep zoom ("kind": "zoom") is a live pack whose depths all come from one baked map (deepzoom.py, shaders/zoom.frag)
    readonly property bool dive: live && meta.kind === "zoom"
    readonly property bool ready: meta !== null && atlasImg.status === Image.Ready && (dive ? mapImg.status === Image.Ready : live || (glyphImg.status === Image.Ready && colourImg.status === Image.Ready))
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
        if (root.pack && !root.saver) FractalZoom.snap(root.screenName);          // a new wallpaper opens at home zoom, as its preview shows it
        root.applied = root.pack;
        root.t0 = Date.now();
        root.frame = 0;
        root.mt = 0;
        root.plunge = 0;
    }
    Component.onCompleted: { panX = view.x; panY = view.y; if (pack) swap(); }

    FileView {
        path: root.applied ? root.applied + "/manifest.json" : ""
        printErrors: false
        watchChanges: true                 // recoloured packs (hc-ascii recolor) update on screen at once
        onFileChanged: reload()
        onLoaded: {
            try { const m = JSON.parse(text()); if (m && m.glyphs > 0 && (m.live === "fractal" || (m.cols > 0 && m.rows > 0))) root.meta = m; } catch (e) {}   // half written: the next change reads it
        }
    }
    // cache: true, so both monitors showing the same pack decode its images once and share one GPU texture each
    Image { id: glyphImg;  visible: false; asynchronous: true; smooth: false; source: root.meta && !root.live ? root.base + "/glyphs.png" + root.rev : "" }
    Image { id: colourImg; visible: false; asynchronous: true; smooth: false; source: root.meta && !root.live ? root.base + "/colours.png" + root.rev : "" }
    Image { id: mapImg;    visible: false; asynchronous: true; smooth: false; source: root.dive ? root.base + "/map.png" : "" }
    Image { id: atlasImg;  visible: false; asynchronous: true; smooth: true;  source: root.meta ? root.base + "/atlas.png" + root.rev : "" }

    // ---- the view, smoothed ----
    // The daemon's offset jumps at once while the windows glide, so the wallpaper glides too: every frame it moves a share of the
    // way to the target (an exponential ease-out, about the windows' glide, independent of the frame rate). Not a Behavior: that
    // restarted with each update of a drag and dropped about 1 frame in 12. Dragging follows tighter.
    readonly property var view: Pan.of(root.screenName)
    // plain values, set once at the start: as bindings (`: view.x`) they followed the daemon at once and only glided by an accident of the order bindings update in
    property real panX: 0
    property real panY: 0
    property real zoom: view.zoom
    // The mouse alone moves the picture too, by a little: up to `reach` screen pixels with the pointer at the screen's edge, glided the same
    // way as a pan (it is added to the pan's target). A monitor the mouse has left keeps its last place.
    readonly property real reach: Effects.mouseReach
    readonly property var scr: Quickshell.screens.find(s => s.name === root.screenName) || null
    readonly property point cursor: Cursor.pos
    property real nudgeX: 0                 // -1 .. 1 from the screen's middle
    property real nudgeY: 0
    onCursorChanged: {
        if (!scr) return;
        const x = (cursor.x - scr.x) / scr.width * 2 - 1, y = (cursor.y - scr.y) / scr.height * 2 - 1;
        if (Math.abs(x) <= 1 && Math.abs(y) <= 1) { nudgeX = x; nudgeY = y; }
    }
    // (an endless deep zoom stays put under the mouse instead: it dives at it)
    readonly property real nudgePan: Effects.mouseOn && !endless ? reach / Math.max(0.01, par) : 0     // in pan units: the picture moves `par` of the pan
    readonly property real targetX: view.x + nudgeX * nudgePan
    readonly property real targetY: view.y + nudgeY * nudgePan
    readonly property real tau: Pan.streaming ? 0.035 : 0.075   // seconds
    readonly property bool still: panX === targetX && panY === targetY
    FrameAnimation {
        running: root.ready && !root.still
        onTriggered: {
            const k = 1 - Math.exp(-Math.min(frameTime, 0.05) / root.tau);   // a long hitch must not jump the picture
            root.panX = Math.abs(root.targetX - root.panX) < 0.05 ? root.targetX : root.panX + (root.targetX - root.panX) * k;
            root.panY = Math.abs(root.targetY - root.panY) < 0.05 ? root.targetY : root.panY + (root.targetY - root.panY) * k;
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
    readonly property real canvasW: meta && meta.cols ? meta.cols * cw : 1
    readonly property real canvasH: meta && meta.rows ? meta.rows * ch : 1
    // at least as big as the screen needs, and a little bigger when zoomed in (Super+scroll)
    // A converted picture (not a fractal, not an animation) is seen whole: it never tiles, and the pan only leans it, at most `leash`
    // screen pixels, easing off towards that. Its pack is about a screen and a margin big (older, wider ones are only held still).
    readonly property bool framed: meta !== null && !live && (meta.framed === true || (!meta.fractal && !/\/fractal-[^\/]*$/.test(applied) && !(meta.frames > 1)))
    readonly property real lean: 48
    readonly property real slack: framed ? 1 + 2 * lean / Math.max(1, width) : 1
    readonly property real cover: Math.max(1, width * slack / canvasW, height * slack / canvasH)
    readonly property real zoomK: 0.3
    readonly property real scale: cover * (1 + (zoom - 1) * zoomK)
    readonly property real par: meta && meta.parallax !== undefined ? meta.parallax : 0.12
    // What happens past the picture's edge (manifest `edge`): wrap (default, endless: packs are made seamless by the converter),
    // clamp (stops dead at the edge), mirror (mirrored past the edge). Old "soft" manifests behave as clamp.
    readonly property string edge: framed ? "clamp" : meta && meta.edge ? (meta.edge === "soft" ? "clamp" : meta.edge) : "wrap"
    readonly property real edgeMode: edge === "mirror" ? 1 : edge === "wrap" ? 2 : 0
    // canvas pixel under the middle of the window: the canvas middle plus the pan times the parallax. A pure function of the pan, so
    // Super+H lands exactly home and going back is as fast as going out. wrap (default): endless, the picture tiles; the number is
    // kept inside one canvas so it stays precise however far you pan.
    function middle(canvasSize, screenSize, pan) {
        const wanted = pan * root.par;
        if (framed) {
            const most = Math.min(Math.max(0, canvasSize / 2 - screenSize / root.scale / 2), root.lean / root.scale);
            return canvasSize / 2 + (most > 0 ? most * Math.tanh(wanted / most) : 0);
        }
        if (edge === "clamp") {
            const room = Math.max(0, canvasSize / 2 - screenSize / root.scale / 2);
            return canvasSize / 2 + Math.max(-room, Math.min(room, wanted));
        }
        if (edge === "wrap") return ((canvasSize / 2 + wanted) % canvasSize + canvasSize) % canvasSize;
        return canvasSize / 2 + wanted;     // mirror: the shader folds it
    }
    // whole pixels when still (sharp glyphs), exact while moving (no 1 px steps in the slow tail)
    readonly property vector2d offsetNow: Qt.vector2d(
        root.still ? Math.round(middle(canvasW, width, panX)) : middle(canvasW, width, panX),
        root.still ? Math.round(middle(canvasH, height, panY)) : middle(canvasH, height, panY))

    // ---- debugging: HC_ASCII_DEBUG=1 logs a blocked QML thread (a 16 ms timer ran late) and frames that came late while moving ----
    readonly property bool debug: Quickshell.env("HC_ASCII_DEBUG") === "1"
    property double lastSwap: 0
    property double lastBeat: 0
    property bool wasMoving: false
    function where() {
        return "pan=" + Math.round(root.panX) + "," + Math.round(root.panY) + " cell=" + Math.floor(root.middle(root.canvasW, root.width, root.panX) / root.cw) + "," + Math.floor(root.middle(root.canvasH, root.height, root.panY) / root.ch)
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

    // the pincushion effect (both ASCII passes): how far a corner pixel's source is pulled in, as a share of its distance from the middle
    readonly property real bend: Effects.bendOn ? Effects.bend : 0

    // ---- drawing: every pixel looks up its cell, the cell's character and its colour (three texture reads, no image of the canvas).
    // Nothing is drawn, and nothing re-rendered, while the picture stands still and no animation runs. ----
    ShaderEffect {
        anchors.fill: parent
        visible: root.ready && !root.live
        property variant glyphs: glyphImg
        property variant colours: colourImg
        property variant atlas: atlasImg
        property vector2d screenPx: Qt.vector2d(width, height)
        property vector2d grid: Qt.vector2d(root.meta && root.meta.cols ? root.meta.cols : 1, root.meta && root.meta.rows ? root.meta.rows : 1)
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
        property real bend: root.bend
        fragmentShader: Qt.resolvedUrl("shaders/ascii.frag.qsb")
    }

    // ---- a live fractal's own motion ----
    // Small and slow, so it stays a wallpaper: the colour bands flow out and back along the fractal's contours, and the view breathes,
    // drifts round a tiny circle and rocks by under a degree. Every wave starts at zero, so a new wallpaper opens exactly as its preview,
    // and none leaves the calm black field of a deep zoom (the phase swings by less than the ground band is wide). The periods share no
    // simple ratio, so it doesn't visibly loop. Speed and off: Effects.qml.
    property real mt: 0                       // seconds of motion since the pack came up
    property double lastTick: 0
    Timer {
        running: !root.saver && root.ready && root.live && root.opacity > 0 && Effects.motionOn
        interval: 50; repeat: true            // 20 steps a second: the picture is characters, more is not seen
        onRunningChanged: root.lastTick = Date.now()
        onTriggered: {
            const t = Date.now();
            root.mt += Math.min(0.2, (t - root.lastTick) / 1000) * Effects.motionSpeed;     // after a sleep it goes on, it doesn't jump
            root.lastTick = t;
        }
    }
    // The screen saver dives in for ever: one "octave" (4x) every 45 s. The shader blends the world with itself at a quarter of the size,
    // so after exactly one octave the picture is the one it started with and the level can wrap round unseen (it never runs out of
    // precision). It turns slowly as it goes, so the same dive never looks quite the same.
    readonly property real octave: Math.log(4)
    property real dived: 0                    // octaves so far
    property real turned: 0
    FrameAnimation {
        running: root.saver && root.ready && root.live
        onTriggered: {
            const dt = Math.min(frameTime, 0.05);
            root.dived = (root.dived + dt / 45 * Effects.saverSpeed) % 1;
            root.turned += dt * 0.02;
            if (root.dive) root.plunge += dt * 0.35 * Effects.saverSpeed;     // about x1.4 a second at normal speed
            root.mt += dt;
        }
    }
    function wave(period) { return Math.sin(2 * Math.PI * mt / period); }
    function cowave(period) { return 1 - Math.cos(2 * Math.PI * mt / period); }
    readonly property real flow: 0.4 * wave(14)                        // radians of the colour phase
    readonly property real breathe: 1 + 0.025 * wave(23)               // times the span
    readonly property real driftX: saver ? 0 : 0.012 * wave(31)                    // in view heights
    readonly property real driftY: saver ? 0 : 0.008 * cowave(43)
    readonly property real rock: saver ? turned : 0.012 * wave(37)      // radians

    // ---- a live fractal ----
    // Two passes. 1: fractal.frag draws the fractal into a small texture, 2x2 texels per character cell. 2: ascii_live.frag turns it into
    // glyphs on a character grid locked to the screen (brightness -> glyph, hue -> colour). The pan moves the view through the fractal's own
    // plane, so it never ends and nothing repeats: how, depends on the family (below). Parallax works as for a baked pack: the picture moves
    // `parallax` times as far as the windows. Nothing is drawn again while the pan stands still.
    readonly property int gcols: Math.ceil(width / cw)
    readonly property int grows: Math.ceil(height / ch)
    // Super+Shift+scroll zooms the fractal out (FractalZoom.level = ln of the factor), far beyond the desktop zoom
    // A deep zoom goes the other way too: Super+Shift+scroll up dives in (negative levels), `zoomGain` times as far per notch, down to the
    // map's deepest span. The screen saver dives to the bottom and comes back up, for ever. The span is kept as a logarithm: the shader
    // gets that, never the tiny number itself.
    readonly property real zoomGain: 2.5
    readonly property real lnHome: dive ? Math.log(meta.view[2]) : 0
    // Mandelbrot and Multibrot dives are endless on a real monitor: computed live (DeepLive.qml), pan anywhere, and deeper than the map
    readonly property bool endless: dive && !saver && meta.zoom.bits !== undefined && Quickshell.screens.some(s => s.name === root.screenName)
    readonly property real floorSpan: 1e-28                 // where float32 differences stop being enough, with room to spare
    readonly property real lnDeep: dive ? Math.log(endless ? Math.min(meta.zoom.deep, floorSpan) : meta.zoom.deep) : 0
    readonly property real lnWide: dive ? Math.log(meta.zoom.wide) : 0
    property real plunge: 0                   // the screen saver's way down and up, in e-folds travelled
    function bounce(x, room) { const m = x % (2 * room); return m < room ? m : 2 * room - m; }
    readonly property real lnSpan: !dive ? 0 : saver ? lnHome - bounce(plunge, lnHome - lnDeep)
        : Math.max(lnDeep, Math.min(lnWide, lnHome + FractalZoom.levelOf(screenName) * zoomGain - Math.log(1 + (zoom - 1) * zoomK)))
    onMetaChanged: if (!saver && screenName) {
        if (meta && meta.kind === "zoom") {
            // worked out from the manifest here: the bindings made from it (endless, lnDeep) may not have caught up yet
            const roams = meta.zoom.bits !== undefined && Quickshell.screens.some(s => s.name === screenName);
            FractalZoom.range(screenName, Math.log((roams ? Math.min(meta.zoom.deep, floorSpan) : meta.zoom.deep) / meta.view[2]) / zoomGain, Math.log(meta.zoom.wide / meta.view[2]) / zoomGain);
        }
        else if (meta) FractalZoom.range(screenName, 0, FractalZoom.max);
    }
    // panning only nudges a deep zoom: at most `leash` screen heights off the target, so there is always something to dive into
    readonly property real leash: 0.35
    function nudge(pan) { return saver ? 0 : leash * Math.tanh(pan * par / Math.max(1, grows * ch) / leash); }
    readonly property real liveSpan: !live ? 1 : dive ? Math.exp(lnSpan) : saver ? meta.view[2] * Math.exp(-dived * octave)
        : meta.view[2] * Math.exp(FractalZoom.levelOf(screenName)) / (1 + (zoom - 1) * zoomK)
    readonly property real unitsPerPx: live ? par * liveSpan / Math.max(1, grows * ch) : 0      // fractal units the picture moves per pixel of pan
    readonly property real ux: saver ? 0 : panX * unitsPerPx
    readonly property real uy: saver ? 0 : panY * unitsPerPx
    // the view as the shader needs it: { centre: [x, y], c: [re, im] }. The pan only MOVES the view over the fractal's plane (nothing is
    // regenerated or morphed): `centre` is the home view plus the pan. The constant `c` is the pack's own, fixed (kali alone lets it
    // drift slowly with the place, so that its mirrored grid never repeats exactly). Nothing ends: the shader turns the plane into an
    // endless world of cells (see fractal.frag), so every place has a fractal in it.
    readonly property var eff: live ? effective() : ({ centre: [0, 0], c: [0, 0] })
    function effective() {
        if (meta.kind === "zoom") return { centre: [0, 0], c: [0, 0] };
        const P = meta.params, v = meta.view;
        // the pan moves the picture along the SCREEN's axes, whatever angle the view is turned by
        const th = v[3], dx = ux * Math.cos(th) - uy * Math.sin(th), dy = ux * Math.sin(th) + uy * Math.cos(th);
        const x = v[0] + dx, y = v[1] + dy;
        switch (meta.kind) {
        case "julia": {
            const t = P.t, dir = P.dir;
            return { centre: [x, y], c: [0.5 * Math.cos(t) - 0.25 * Math.cos(2 * t) + P.d * Math.cos(dir), 0.5 * Math.sin(t) - 0.25 * Math.sin(2 * t) + P.d * Math.sin(dir)] };
        }
        case "sinejulia":
            return { centre: [x, y], c: [P.c[0], P.c[1]] };
        case "kali":
            return { centre: [x, y], c: [P.c[0] + 0.06 * (Math.sin(0.37 * x) - Math.sin(0.37 * v[0])), P.c[1] + 0.06 * (Math.cos(0.29 * y) - Math.cos(0.29 * v[1]))] };
        case "formula":
        case "deep":
            return { centre: [x, y], c: [P.c[0], P.c[1]] };
        case "juliapow":
            return { centre: [x, y], c: [P.r * Math.cos(P.t), P.r * Math.sin(P.t)] };
        case "newtonsin":
            return { centre: [x, y], c: [P.h, 0] };
        default:                             // flow / smoke: waves of incommensurate frequencies, endless as they are
            return { centre: [x, y], c: [0, 0] };
        }
    }
    readonly property var wflat: live && meta.params.waves ? [].concat(meta.params.waves[0], meta.params.waves[1], meta.params.waves[2]) : []
    // the pack's five colours (manifest `palette`: ground, shadow, the picked colour, light, pale)
    function pal(i) { return live && paletteOverride ? paletteOverride[i] : live && meta.palette ? meta.palette[i] : "#000000"; }
    function wv(i) { const w = wflat[i]; return w ? Qt.vector4d(w[0], w[1], w[2], w[3]) : Qt.vector4d(0, 0, 0, 0); }
    readonly property int kindIndex: live ? ({ julia: 0, sinejulia: 1, kali: 2, flow: 3, smoke: 3, juliapow: 4, newtonsin: 5, formula: 6, deep: 6, newton: 7, mandelbrot: 8, multibrot: 8, zoom: 0 })[meta.kind] : 0

    ShaderEffect {
        id: fractalGen
        width: root.gcols * 2; height: root.grows * 2
        visible: root.live && !root.dive
        property vector2d centre: Qt.vector2d(root.eff.centre[0] + root.driftX * root.liveSpan, root.eff.centre[1] + root.driftY * root.liveSpan)
        property vector2d cpar: Qt.vector2d(root.eff.c[0], root.eff.c[1])
        property real span: root.liveSpan * root.breathe
        property real spanBase: root.live ? meta.view[2] * root.breathe : 1       // both breathe, so the zoom octaves stay put
        property real theta: root.live ? meta.view[3] + root.rock : 0
        property vector2d home: root.live ? Qt.vector2d(meta.view[0], meta.view[1]) : Qt.vector2d(0, 0)
        property real cellsz: root.live && meta.world ? meta.world : 0
        property real jitter: root.live && meta.jitter ? meta.jitter : 0.1
        property real seed: root.live && meta.seed ? (meta.seed % 997) + 0.5 : 0.5
        property real aspect: (root.gcols * root.cw) / Math.max(1, root.grows * root.ch)
        property real kind: root.kindIndex
        property real maxit: root.live && meta.params.maxit ? meta.params.maxit : 60
        property real power: root.live && (meta.params.power || meta.params.n) ? (meta.params.power || meta.params.n) : 2
        property real scale: root.live && meta.params.scale ? meta.params.scale : 1
        property real bands: root.live && meta.bands ? meta.bands : 1
        property real phase: root.live ? (meta.phase || 0) + root.flow : 0
        property real gamma: root.live && meta.gamma ? meta.gamma : 2.2
        property color c0: { root.paletteOverride; return root.pal(0); }
        property color c1: { root.paletteOverride; return root.pal(1); }
        property color c2: { root.paletteOverride; return root.pal(2); }
        property color c3: { root.paletteOverride; return root.pal(3); }
        property color c4: { root.paletteOverride; return root.pal(4); }
        property vector4d w0: root.wv(0); property vector4d w1: root.wv(1); property vector4d w2: root.wv(2); property vector4d w3: root.wv(3)
        property vector4d w4: root.wv(4); property vector4d w5: root.wv(5); property vector4d w6: root.wv(6); property vector4d w7: root.wv(7)
        property vector4d w8: root.wv(8); property vector4d w9: root.wv(9); property vector4d w10: root.wv(10)
        // a random formula ships its own shader (compiled into the pack); the families share fractal.frag
        fragmentShader: root.live && meta.shader ? root.base + "/" + meta.shader : Qt.resolvedUrl("shaders/fractal.frag.qsb")
    }
    ShaderEffect {
        id: zoomGen
        width: root.gcols * 2; height: root.grows * 2
        visible: root.dive && !root.roaming
        property variant map: mapImg
        property vector2d mapSize: Qt.vector2d(root.dive ? root.meta.zoom.width : 1, root.dive ? root.meta.zoom.rows : 1)
        property vector2d offset: Qt.vector2d(root.nudge(root.panX) + root.driftX, root.nudge(root.panY) + root.driftY)
        property real lnSpan: root.lnSpan + Math.log(root.breathe)
        property real lnR0: root.dive ? Math.log(root.meta.zoom.r0) : 0
        property real vmax: root.dive ? root.meta.zoom.vmax : 8
        property real theta: root.rock
        property real aspect: (root.gcols * root.cw) / Math.max(1, root.grows * root.ch)
        property real phase: root.flow * 0.3
        property color c0: { root.paletteOverride; return root.pal(0); }
        property color c1: { root.paletteOverride; return root.pal(1); }
        property color c2: { root.paletteOverride; return root.pal(2); }
        property color c3: { root.paletteOverride; return root.pal(3); }
        property color c4: { root.paletteOverride; return root.pal(4); }
        fragmentShader: Qt.resolvedUrl("shaders/zoom.frag.qsb")
    }
    Loader {
        id: roam
        active: root.endless && root.ready
        sourceComponent: DeepLive {
            width: root.gcols * 2; height: root.grows * 2
            meta: root.meta
            // no breathing here: every change of the view computes the whole picture again
            span: Math.exp(root.lnSpan)
            panX: root.panX; panY: root.panY
            perPx: root.par / Math.max(1, root.grows * root.ch)
            screenName: root.screenName
            mouse: root.aimAt
            pal: [root.pal(0), root.pal(1), root.pal(2), root.pal(3), root.pal(4)]
        }
    }
    // the mouse on this monitor in the endless dive's own units: view heights from the middle of the texture, through the same
    // pincushion as the picture (ascii_live.frag). The middle when it is elsewhere.
    readonly property vector2d aimAt: {
        if (!endless || !scr) return Qt.vector2d(0, 0);
        let x = cursor.x - scr.x, y = cursor.y - scr.y;
        if (x < 0 || y < 0 || x > scr.width || y > scr.height) return Qt.vector2d(0, 0);
        const hw = width / 2, hh = height / 2, dx = x - hw, dy = y - hh, k = 1 - bend * (dx * dx + dy * dy) / (hw * hw + hh * hh);
        const gw = gcols * cw, gh = Math.max(1, grows * ch);
        return Qt.vector2d((hw + dx * k - gw / 2) / gh, (hh + dy * k - gh / 2) / gh);
    }
    // until the first reference arrives (or without hc-orbit) the baked map is shown
    readonly property bool roaming: roam.item !== null && roam.item.shown
    ShaderEffectSource {
        id: fractalTex
        sourceItem: root.roaming ? roam.item : root.dive ? zoomGen : fractalGen
        textureSize: Qt.size(fractalGen.width, fractalGen.height)
        live: root.live
        hideSource: true
        smooth: true
        visible: false
    }
    ShaderEffect {
        anchors.fill: parent
        visible: root.ready && root.live
        property variant fractal: fractalTex
        property variant atlas: atlasImg
        property vector2d screenPx: Qt.vector2d(width, height)
        property vector2d gridPx: Qt.vector2d(root.gcols * root.cw, root.grows * root.ch)
        property vector2d cellPx: Qt.vector2d(root.cw, root.ch)
        property vector2d tilePx: Qt.vector2d(root.meta ? root.meta.tile[0] : 1, root.meta ? root.meta.tile[1] : 1)
        property real tiles: root.meta ? root.meta.glyphs : 1
        property real gain: root.meta && root.meta.gain ? root.meta.gain : 1.7
        property color bg: root.meta ? root.meta.background : "#000000"
        property real bend: root.bend
        fragmentShader: Qt.resolvedUrl("shaders/ascii_live.frag.qsb")
    }

    // ---- vignette (Effects, off by default): the corners fall off into the dark ----
    // A circle drawn on a square and stretched to the screen, so it is an ellipse of the screen's shape.
    Shape {
        visible: Effects.vignetteOn
        opacity: Effects.vignette
        width: 1000; height: 1000
        transform: Scale { xScale: root.width / 1000; yScale: root.height / 1000 }
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: 500; centerY: 500; focalX: 500; focalY: 500
                centerRadius: 707.2
                GradientStop { position: 0.38; color: "#00000000" }
                GradientStop { position: 0.55; color: "#39000000" }
                GradientStop { position: 0.7; color: "#73000000" }
                GradientStop { position: 0.85; color: "#bd000000" }
                GradientStop { position: 1.0; color: "#f3000000" }
            }
            PathRectangle { width: 1000; height: 1000 }
        }
    }
}
