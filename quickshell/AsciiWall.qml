import QtQuick
import Quickshell
import Quickshell.Io

// An .asciiwall pack (made by ascii-wallpaper's asciiwall.py), drawn by a shader. The canvas is bigger than the
// screen; it follows the desktop's pan with `parallax` (slower than the windows) and glides after every jump.
Item {
    id: root
    property string pack: ""            // folder of the pack
    property string screenName: ""
    property var meta: null             // manifest.json
    readonly property string base: "file://" + pack
    readonly property bool ready: meta !== null && glyphImg.status === Image.Ready && colourImg.status === Image.Ready && atlasImg.status === Image.Ready

    onPackChanged: { meta = null; shown = false; }
    FileView {
        path: root.pack ? root.pack + "/manifest.json" : ""
        printErrors: false
        onLoaded: { try { root.meta = JSON.parse(text()); } catch (e) { root.meta = null; } }
    }
    Image { id: glyphImg; visible: false; asynchronous: true; smooth: false; cache: false; source: root.meta ? root.base + "/glyphs.png" : "" }
    Image { id: colourImg; visible: false; asynchronous: true; smooth: false; cache: false; source: root.meta ? root.base + "/colours.png" : "" }
    Image { id: atlasImg; visible: false; asynchronous: true; smooth: true; cache: false; source: root.meta ? root.base + "/atlas.png" : "" }

    // the view, smoothed: the daemon's offset jumps at once, the windows glide, so the wallpaper glides too
    readonly property var view: Pan.of(root.screenName)
    property real panX: view.x
    property real panY: view.y
    property real zoom: view.zoom
    // Smoothing: every frame the wallpaper moves a share of the way to where the daemon says it should be (an
    // exponential ease-out, about the windows' glide). A Behavior/NumberAnimation was used before and restarted with every
    // update of a drag (60 a second): the first frame after each restart doesn't move, so about 1 frame in 12 repeated.
    // This one never restarts. Dragging the desktop follows tighter (the windows ease only ~120 ms then).
    readonly property real tau: Pan.streaming ? 0.035 : 0.075   // seconds
    FrameAnimation {
        running: !root.still
        onTriggered: {
            const k = 1 - Math.exp(-frameTime / root.tau);
            root.panX = Math.abs(root.view.x - root.panX) < 0.05 ? root.view.x : root.panX + (root.view.x - root.panX) * k;
            root.panY = Math.abs(root.view.y - root.panY) < 0.05 ? root.view.y : root.panY + (root.view.y - root.panY) * k;
        }
    }
    // still: whole pixels, so the glyphs stay sharp. Moving: exact, so the slow quarter-speed motion has no 1 px steps
    readonly property bool still: panX === view.x && panY === view.y
    Behavior on zoom { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    // animation: frames are stacked down the glyph texture
    property int frame: 0
    Timer {
        running: root.ready && root.meta.frames > 1
        interval: root.meta ? Math.max(16, 1000 / Math.max(1, root.meta.fps)) : 1000
        repeat: true
        onTriggered: root.frame = (root.frame + 1) % root.meta.frames
    }

    readonly property real cw: meta ? meta.cell[0] : 6
    readonly property real ch: meta ? meta.cell[1] : 12
    readonly property real canvasW: meta ? meta.cols * cw : 1
    readonly property real canvasH: meta ? meta.rows * ch : 1
    // at least as big as the screen needs, and a little bigger when zoomed in (Super+scroll)
    readonly property real cover: Math.max(1, width / canvasW, height / canvasH)
    readonly property real zoomK: 0.3
    readonly property real scale: cover * (1 + (zoom - 1) * zoomK)
    readonly property real par: meta && meta.parallax !== undefined ? meta.parallax : 0.25
    // "clamp" in the manifest stops the picture at its edge; anything else mirrors it, so the wallpaper never stops moving
    readonly property bool clampEdge: meta !== null && meta.edge === "clamp"
    // canvas pixel under the middle of the window: the canvas middle plus the pan times the parallax, kept inside the canvas
    function middle(canvasSize, screenSize, pan) {
        const half = screenSize / root.scale / 2;
        const lo = Math.min(half, canvasSize / 2), hi = Math.max(canvasSize - half, canvasSize / 2);
        const wanted = canvasSize / 2 + pan * root.par;
        if (!clampEdge) return wanted;     // mirrored by the shader: pan as far as you like
        return Math.max(lo, Math.min(hi, wanted));
    }

    // HC_ASCII_DEBUG=1: log (1) STALL: the QML thread was blocked (a 16 ms timer ran late) and (2) GAP: a frame came late
    // while the picture was moving the whole time (a pause in your panning doesn't count)
    readonly property bool debug: Quickshell.env("HC_ASCII_DEBUG") === "1"
    property double lastSwap: 0
    property double lastBeat: 0
    property bool wasMoving: false
    function where() {
        return "pan=" + Math.round(root.panX) + "," + Math.round(root.panY) + " cell=" + Math.floor(root.middle(root.canvasW, root.width, root.panX) / root.cw) + "," + Math.floor(root.middle(root.canvasH, root.height, root.panY) / root.ch)
            + " streaming=" + Pan.streaming;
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

    // The characters are drawn live: every pixel looks up its cell, the cell's character and its colour (a few texture reads,
    // no image of the canvas). Optionally (HC_ASCII_BAKE=1) a still pack is drawn once into one big texture (5760 x 3600 px,
    // about 80 MB of GPU memory) and panning then scrolls that picture, which was not faster: the lag was the smoothing.
    readonly property bool bake: meta !== null && meta.frames <= 1 && Quickshell.env("HC_ASCII_BAKE") === "1"   // HC_ASCII_BAKE=1: draw a still pack into one texture first and scroll that (an image: the characters are no longer drawn live)
    Item {
        id: canvasItem
        width: root.canvasW; height: root.canvasH
        Glyphs {
            anchors.fill: parent
            visible: root.ready && root.bake
            screen: Qt.vector2d(root.canvasW, root.canvasH)
            offset: Qt.vector2d(root.canvasW / 2, root.canvasH / 2)
            zoom: 1
            mirrorOn: 0
        }
    }
    ShaderEffectSource {
        id: baked
        sourceItem: canvasItem
        textureSize: Qt.size(root.canvasW, root.canvasH)
        live: false
        hideSource: true
        smooth: true
        visible: false
        onSourceItemChanged: scheduleUpdate()
    }
    onReadyChanged: if (ready && bake) refresh.restart()
    // one frame after the glyph shader has everything it needs
    Timer { id: refresh; interval: 50; onTriggered: baked.scheduleUpdate() }
    property bool shown: false
    Timer { id: reveal; interval: 120; running: root.ready && root.bake; onTriggered: root.shown = true }

    ShaderEffect {
        anchors.fill: parent
        visible: root.bake && root.shown
        property variant canvas: baked
        property vector2d screenPx: Qt.vector2d(width, height)
        property vector2d canvasPx: Qt.vector2d(root.canvasW, root.canvasH)
        property vector2d offsetPx: root.offsetNow
        property real scale: root.scale
        property real mirror: root.clampEdge ? 0 : 1
        fragmentShader: Qt.resolvedUrl("shaders/blit.frag.qsb")
    }
    Glyphs {
        anchors.fill: parent
        visible: root.ready && !root.bake
        screen: Qt.vector2d(width, height)
        offset: root.offsetNow
        zoom: root.scale
        mirrorOn: root.clampEdge ? 0 : 1
    }

    // whole pixels when still (sharp glyphs), exact while moving (no 1 px steps in the slow tail)
    readonly property vector2d offsetNow: Qt.vector2d(
        root.still ? Math.round(middle(canvasW, width, panX)) : middle(canvasW, width, panX),
        root.still ? Math.round(middle(canvasH, height, panY)) : middle(canvasH, height, panY))

    // the glyph shader: what is on `screen` pixels, around canvas pixel `offset`, at `zoom` screen pixels per canvas pixel
    component Glyphs: ShaderEffect {
        property vector2d screen
        property vector2d offset
        property real zoom: 1
        property real mirrorOn: 1
        property variant glyphs: glyphImg
        property variant colours: colourImg
        property variant atlas: atlasImg
        property vector2d screenPx: screen
        property vector2d grid: Qt.vector2d(root.meta ? root.meta.cols : 1, root.meta ? root.meta.rows : 1)
        property vector2d cellPx: Qt.vector2d(root.cw, root.ch)
        property vector2d tilePx: Qt.vector2d(root.meta ? root.meta.tile[0] : 1, root.meta ? root.meta.tile[1] : 1)
        property vector2d offsetPx: offset
        property real scale: zoom
        property real tiles: root.meta ? root.meta.glyphs : 1
        property real frame: root.frame
        property real frames: root.meta ? root.meta.frames : 1
        property real mirror: mirrorOn
        property real gain: root.meta && root.meta.gain ? root.meta.gain : 1.7
        property color bg: root.meta ? root.meta.background : "#000000"
        fragmentShader: Qt.resolvedUrl("shaders/ascii.frag.qsb")
    }
}
