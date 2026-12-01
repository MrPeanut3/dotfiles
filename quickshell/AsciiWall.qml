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
    readonly property bool ready: meta !== null && glyphs.status === Image.Ready && colours.status === Image.Ready && atlas.status === Image.Ready

    onPackChanged: meta = null
    FileView {
        path: root.pack ? root.pack + "/manifest.json" : ""
        printErrors: false
        onLoaded: { try { root.meta = JSON.parse(text()); } catch (e) { root.meta = null; } }
    }
    Image { id: glyphs; visible: false; asynchronous: true; smooth: false; cache: false; source: root.meta ? root.base + "/glyphs.png" : "" }
    Image { id: colours; visible: false; asynchronous: true; smooth: false; cache: false; source: root.meta ? root.base + "/colours.png" : "" }
    Image { id: atlas; visible: false; asynchronous: true; smooth: true; cache: false; source: root.meta ? root.base + "/atlas.png" : "" }

    // the view, smoothed: the daemon's offset jumps at once, the windows glide, so the wallpaper glides too
    readonly property var view: Pan.of(root.screenName)
    property real panX: view.x
    property real panY: view.y
    property real zoom: view.zoom
    // the same ease as the windows' glide (hc-glide, 0.22 1 0.36 1, 360 ms; 120 ms while dragging the desktop),
    // so the wallpaper and the windows arrive together
    readonly property int glide: Pan.streaming ? 120 : 360
    readonly property var glideCurve: [0.22, 1, 0.36, 1, 1, 1]
    Behavior on panX { NumberAnimation { duration: root.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: root.glideCurve } }
    Behavior on panY { NumberAnimation { duration: root.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: root.glideCurve } }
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

    ShaderEffect {
        anchors.fill: parent
        visible: root.ready
        property variant glyphs: glyphs
        property variant colours: colours
        property variant atlas: atlas
        property vector2d screenPx: Qt.vector2d(width, height)
        property vector2d grid: Qt.vector2d(root.meta ? root.meta.cols : 1, root.meta ? root.meta.rows : 1)
        property vector2d cellPx: Qt.vector2d(root.cw, root.ch)
        property vector2d tilePx: Qt.vector2d(root.meta ? root.meta.tile[0] : 1, root.meta ? root.meta.tile[1] : 1)
        property vector2d offsetPx: root.still
            ? Qt.vector2d(Math.round(root.middle(root.canvasW, width, root.panX)), Math.round(root.middle(root.canvasH, height, root.panY)))
            : Qt.vector2d(root.middle(root.canvasW, width, root.panX), root.middle(root.canvasH, height, root.panY))
        property real scale: root.scale
        property real tiles: root.meta ? root.meta.glyphs : 1
        property real frame: root.frame
        property real frames: root.meta ? root.meta.frames : 1
        property real mirror: root.clampEdge ? 0 : 1
        property real gain: root.meta && root.meta.gain ? root.meta.gain : 1.7
        property color bg: root.meta ? root.meta.background : "#000000"
        fragmentShader: Qt.resolvedUrl("shaders/ascii.frag.qsb")
    }
}
