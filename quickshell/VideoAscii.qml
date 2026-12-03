import QtQuick
import Quickshell
import Quickshell.Io

// A video as ASCII, drawn live: the placed video goes into a small texture (2x2 texels per character cell) and ascii_live.frag turns
// that into coloured characters, the same pass the live fractals use. Nothing is converted beforehand.
Item {
    id: root
    property string path: ""
    property var view: Looks.defaults.view
    property var play: Looks.defaults.play
    property var ascii: Looks.defaults.ascii
    property bool quiet: false
    property real sw: width
    property real sh: height
    width: sw; height: sh

    readonly property int cw: parseInt(ascii.cell) || 6
    readonly property int ch: cw * 2
    readonly property int cols: Math.ceil(sw / cw)
    readonly property int rows: Math.ceil(sh / ch)
    property string atlasPath: ""
    property int glyphs: 0
    function glyphsFor() { if (maker.running) return; maker.command = [Looks.script, "atlas", root.ascii.cell]; maker.running = true; }
    onCwChanged: glyphsFor()
    Component.onCompleted: glyphsFor()
    Process {
        id: maker
        stdout: StdioCollector { onStreamFinished: { const w = text.trim().split(" "); if (w.length === 2) { root.atlasPath = w[0]; root.glyphs = parseInt(w[1]); } } }
    }

    WallImage {
        id: picture
        sw: root.cols * root.cw; sh: root.rows * root.ch
        path: root.path; view: root.view; play: root.play; quiet: root.quiet
    }
    ShaderEffectSource { id: small; sourceItem: picture; textureSize: Qt.size(root.cols * 2, root.rows * 2); hideSource: true; smooth: true; mipmap: true; visible: false }
    Image { id: atlas; visible: false; asynchronous: true; source: root.atlasPath ? "file://" + root.atlasPath : "" }
    ShaderEffect {
        anchors.fill: parent
        visible: atlas.status === Image.Ready && root.glyphs > 0
        property variant fractal: small
        property variant atlas: atlas
        property vector2d screenPx: Qt.vector2d(root.sw, root.sh)
        property vector2d gridPx: Qt.vector2d(root.cols * root.cw, root.rows * root.ch)
        property vector2d cellPx: Qt.vector2d(root.cw, root.ch)
        property vector2d tilePx: Qt.vector2d(root.cw * 2, root.ch * 2)
        property real tiles: root.glyphs
        property real gain: root.ascii.gain
        property color bg: "#000000"
        property real bend: Effects.bendOn ? Effects.bend : 0
        fragmentShader: Qt.resolvedUrl("shaders/ascii_live.frag.qsb")
    }
}
