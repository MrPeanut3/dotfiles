// A live flower drawn in coloured characters: <flower>.frag (lily, rose, sunflower, tulip) draws it in colour into a small texture (2x4 texels per character cell),
// flower_ascii.frag turns that into glyphs. It does not follow the desktop's pan or zoom. `settings` is what bin/hc-garden saves.
// One cycle: bloom (`bloom` seconds), then open for ever, or for `hold` seconds, after which it scatters and grows again.
// 30 frames a second; nothing at all is redrawn once it is open with no sway and no particles.
import QtQuick
import Quickshell

Item {
    id: root
    property var settings: null
    property bool frozen: false        // fully open and still: thumbnails
    readonly property bool ok: settings !== null && atlas.status === Image.Ready
    function of(key, fallback) { return settings && settings[key] !== undefined ? settings[key] : fallback; }

    readonly property var kinds: ["lily", "rose", "sunflower", "tulip"]
    readonly property string flower: kinds.indexOf(of("flower", "lily")) >= 0 ? of("flower", "lily") : "lily"
    onFlowerChanged: replay()
    readonly property int cw: of("cell", 4)
    readonly property int ch: cw * 2
    readonly property int cols: Math.ceil(width / cw)
    readonly property int rows: Math.ceil(height / ch)
    readonly property real bloom: of("bloom", 13)
    readonly property real hold: of("hold", 0)
    readonly property real wind: of("wind", of("sway", 1))          // 0 still .. 5 storm
    readonly property real blow: wind * of("winddir", 1)            // signed: > 0 blows to the right
    readonly property real sway: wind > 0 ? Math.min(3, 0.4 + 0.6 * wind) : 0     // how restless the flower is
    readonly property real rain: of("rain", 0)
    readonly property real fireflies: of("fireflies", 0)
    readonly property real particles: of("particles", 1)
    readonly property real fade: 3             // seconds to scatter

    // the clock: seconds since this flower began to grow
    property double t0: Date.now()
    property real now: 0
    property int round: 0                      // how many times it has regrown: each time a new shape
    function replay() { t0 = Date.now(); now = 0; round = 0; }
    readonly property bool finite: hold > 0
    readonly property real period: bloom + hold + fade
    readonly property real inCycle: finite ? now % period : now
    // the shader's bloom runs 0.8 .. 13 whatever the chosen speed; afterwards the age only has to stay large
    readonly property real age: frozen ? 15 : 0.8 + inCycle * 12.2 / bloom
    readonly property bool settled: !finite && wind === 0 && particles === 0 && rain === 0 && fireflies === 0 && age > 14
    onBloomChanged: replay()
    onHoldChanged: replay()

    Timer {
        running: root.ok && !root.frozen && !root.settled && root.visible; repeat: true; interval: 33
        onTriggered: {
            root.now = (Date.now() - root.t0) / 1000;
            if (root.finite) root.round = Math.floor(root.now / root.period);
        }
    }

    Image { id: atlas; visible: false; asynchronous: true
        source: root.settings ? "file://" + Theme.stateDir + "/garden/atlas-" + root.cw + ".png" : "" }
    ShaderEffect {
        id: gen
        width: root.cols * 2; height: root.rows * 4
        visible: root.ok
        property vector2d screenPx: Qt.vector2d(root.cols * root.cw, root.rows * root.ch)
        property real seed: (root.of("seed", 3) + root.round * 17) % 997
        property color petal: root.of("colour", "#e8508a")
        property real age: root.age
        property real time: root.now
        property real swayAmt: root.sway
        property real motes: root.particles
        property real blow: root.blow
        property real rain: root.rain
        property real flies: root.fireflies
        property real scatter: root.finite && !root.frozen ? Math.max(0, Math.min(1, (root.inCycle - root.bloom - root.hold) / root.fade)) : 0
        fragmentShader: Qt.resolvedUrl("shaders/" + root.flower + ".frag.qsb")
    }
    ShaderEffectSource { id: tex; sourceItem: gen; textureSize: Qt.size(gen.width, gen.height); hideSource: true; smooth: true; visible: false }
    ShaderEffect {
        anchors.fill: parent
        visible: root.ok
        property variant flower: tex
        property variant atlas: atlas
        property vector2d screenPx: Qt.vector2d(width, height)
        property vector2d gridPx: Qt.vector2d(root.cols * root.cw, root.rows * root.ch)
        property vector2d cellPx: Qt.vector2d(root.cw, root.ch)
        property vector2d tilePx: Qt.vector2d(root.cw * 2, root.ch * 2)
        property real tiles: Math.max(5, Math.round(atlas.sourceSize.width / (root.cw * 2)))
        property real gain: 2.0
        property real time: root.now
        property real blow: root.blow
        property real rain: root.rain
        fragmentShader: Qt.resolvedUrl("shaders/flower_ascii.frag.qsb")
    }
}
