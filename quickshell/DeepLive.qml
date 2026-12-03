import QtQuick
import Quickshell
import Quickshell.Io

// The endless deep zoom's picture: a Mandelbrot or Multibrot dive computed live (shaders/zoomlive.frag), so the desktop's pan moves
// through it without end and scrolling dives in wherever you are. Where the view is, to full precision, is a high-precision reference
// point (kept as text, moved by bin/hc-orbit) plus a small offset kept here. It starts on the pack's own target.
ShaderEffect {
    id: root
    property var meta: null                 // the zoom pack's manifest
    property real span: 1                   // view height in plane units
    property real panX: 0                   // the desktop's pan, glided
    property real panY: 0
    property real perPx: 0                  // view heights the picture moves per pixel of pan
    property string screenName: ""
    property var pal: []                    // five colours
    readonly property bool shown: len > 0 && orbitImg.status === Image.Ready

    readonly property var dive: meta.zoom
    readonly property var target: dive.centre
    // the reference in the shader, and the one on its way
    property var from: target
    property real len: 0
    property real periodic: 0
    property real maxit: 1000
    property real base: 0
    Behavior on base { enabled: root.shown; NumberAnimation { duration: 400 } }
    property real offX: 0                   // view's middle from the reference, plane units
    property real offY: 0
    property real lastX: panX
    property real lastY: panY
    property real asked: 0                  // the span the last reference was made for
    property var sent: null                 // { dx, dy, span } on the way
    property var arrived: null              // its reply, while the orbit image loads
    property int count: 0
    property bool again: false

    onPanXChanged: { aiming = false; offX += (panX - lastX) * perPx * span; lastX = panX; check(); }
    onPanYChanged: { aiming = false; offY += (panY - lastY) * perPx * span; lastY = panY; check(); }

    // Zooming keeps the spot under the mouse where it is. If that spot is smooth or black, zooming in also draws the nearest detail to
    // it (the helper's `pull`) in under the mouse, so a dive never ends in nothing. Panning is left alone.
    property vector2d mouse: Qt.vector2d(0, 0)     // view heights from the middle
    property real aimX: 0                          // the nearest detail to the mouse, from the reference, plane units
    property real aimY: 0
    property vector2d aimedFor: Qt.vector2d(0, 0)  // where the mouse was when that was looked for
    property bool aiming: false
    property bool homing: false                    // on the way back to the start: the mouse has no say
    property real lastSpan: span
    onSpanChanged: {
        const before = lastSpan, r = span / before;
        lastSpan = span;
        if (homing) { check(); return; }
        let px = offX + mouse.x * before, py = offY + mouse.y * before;      // the point under the mouse
        if (aiming && Math.hypot(mouse.x - aimedFor.x, mouse.y - aimedFor.y) > 0.12) { aiming = false; ask(); }
        if (aiming && r < 1 && Math.hypot(aimX - px, aimY - py) > 0.08 * before) { px += (aimX - px) * (1 - r * r); py += (aimY - py) * (1 - r * r); }
        offX = px - mouse.x * span; offY = py - mouse.y * span;
        check();
    }
    // Super+Shift+0: back to the start, place as well as depth
    property int epoch: 0                          // replies asked for before going home are dropped
    Connections {
        target: FractalZoom
        function onHomed(name) { if (name === root.screenName) { root.epoch++; root.homing = true; root.aiming = false; root.from = root.target; root.offX = 0; root.offY = 0; root.ask(); } }
        function onNotched(name) { if (name === root.screenName) { root.homing = false; root.ask(); } }     // look again round the mouse
    }
    Component.onCompleted: Cursor.users++
    Component.onDestruction: Cursor.users--

    // the reference follows the view: every few tenths of a screen of pan, and as the depth changes. Not for float32's sake (that would
    // take hundreds of screens) but for the colours, which are measured from the lowest count in the view.
    function check() { if (Math.hypot(offX, offY) > 0.35 * span || asked <= 0 || span < asked / 1.6 || span > asked * 1.6) ask(); }
    function ask() {
        if (sent || arrived) { again = true; return; }
        if (!helper.running) return;
        sent = { dx: offX, dy: offY, span: span, mouse: mouse, from: from, epoch: epoch };
        asked = span;
        helper.write(JSON.stringify({ id: ++count, target: target, from: from, dx: offX, dy: offY, span: span, at: [mouse.x, mouse.y], power: dive.power || 2, period: dive.period || 0 }) + "\n");
    }
    function take() {
        if (!arrived || orbitImg.status !== Image.Ready) return;
        len = arrived.length; periodic = arrived.periodic ? 1 : 0; maxit = arrived.maxit; base = arrived.base;
        if (sent.epoch === epoch) {
            from = arrived.centre;
            offX -= sent.dx; offY -= sent.dy;
            aimX = arrived.pull[0] * sent.span; aimY = arrived.pull[1] * sent.span;
            aimedFor = sent.mouse; aiming = !homing;
        } else again = true;                    // asked from before going home: ask again from there
        sent = null; arrived = null;
        if (again) { again = false; check(); }
    }

    Process {
        id: helper
        running: true
        stdinEnabled: true
        command: [Quickshell.env("HOME") + "/.local/bin/hc-orbit"]
        onStarted: root.ask()
        stdout: SplitParser { onRead: line => {
            let r; try { r = JSON.parse(line); } catch (e) { return; }
            if (r.error) { console.warn("hc-orbit: " + r.error); root.sent = null; return; }
            root.arrived = r;
            orbitImg.source = "file://" + r.orbit;
            root.take();
        } }
    }
    // the new orbit replaces the old only once it is loaded: the picture never reads half of each
    Image { id: orbitImg; visible: false; asynchronous: false; smooth: false; cache: false; onStatusChanged: root.take() }

    property variant orbit: orbitImg
    property vector2d offset: Qt.vector2d(offX / span, offY / span)
    property real aspect: width / Math.max(1, height)
    property real power: dive.power || 2
    property color c0: pal[0] || "#000000"
    property color c1: pal[1] || "#000000"
    property color c2: pal[2] || "#000000"
    property color c3: pal[3] || "#000000"
    property color c4: pal[4] || "#000000"
    fragmentShader: Qt.resolvedUrl("shaders/zoomlive.frag.qsb")
}
