import QtQuick
import QtQuick.Shapes

// The equalizer: on/off, what it applies to (music only or every app), presets, and ten bands you drag
// up and down (±12 dB) along a curve. Double click a band to flatten it. Changes are heard at once.
MusicPage {
    id: page
    property var app
    readonly property var eq: Music.eq
    readonly property var labels: ["32", "64", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    spacing: 22
    Component.onCompleted: Music.loadEq()

    Item {
        width: parent.width; height: 70
        Column {
            x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 4
            T { text: "Equalizer"; font.pixelSize: 30; font.weight: Font.Bold }
            T { text: page.eq.on ? (page.eq.scope === "all" ? "Shaping every app's sound" : "Shaping Spotify's sound") : "Off: the sound goes out unchanged"; font.pixelSize: 13; color: Theme.muted }
        }
        // the switch
        Item {
            anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
            width: 64; height: 32
            Rectangle { anchors.fill: parent; color: page.eq.on ? Theme.accent : Theme.raised; border.width: page.eq.on ? 0 : 1; border.color: Theme.line
                Behavior on color { ColorAnimation { duration: Theme.fast } } }
            Rectangle { y: 4; x: page.eq.on ? parent.width - width - 4 : 4; width: 24; height: 24; color: page.eq.on ? Theme.accentFg : Theme.fg
                Behavior on x { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Music.eqSet({ on: !page.eq.on }) }
        }
    }

    // where it applies
    Row {
        x: 10; spacing: 6
        T { height: 32; text: "Applies to"; font.pixelSize: 13; color: Theme.muted; rightPadding: 8 }
        Btn { h: 32; text: "Spotify"; on: page.eq.scope !== "all"; onClicked: Music.eqSet({ scope: "music" }) }
        Btn { h: 32; text: "Every app"; on: page.eq.scope === "all"; onClicked: Music.eqSet({ scope: "all" }) }
    }

    // presets
    Column {
        width: parent.width; spacing: 10
        T { x: 10; text: "Presets"; font.pixelSize: 16; font.weight: Font.Medium }
        Flow {
            x: 10; width: parent.width - 20; spacing: 6
            Repeater {
                model: page.eq.presets || []
                Btn { required property string modelData; h: 32; text: modelData; on: page.eq.preset === modelData; onClicked: Music.eqSet({ preset: modelData }) }
            }
            Btn { visible: page.eq.preset === "Custom"; h: 32; text: "Custom"; on: true }
        }
    }

    // ---- the bands ----
    Rectangle {
        id: board
        width: parent.width; height: 360
        color: Theme.raised
        opacity: page.eq.on ? 1 : 0.55
        Behavior on opacity { NumberAnimation { duration: Theme.med } }
        readonly property real padL: 56
        readonly property real padR: 24
        readonly property real padT: 28
        readonly property real padB: 52
        readonly property real plotW: width - padL - padR
        readonly property real plotH: height - padT - padB
        function xOf(i) { return padL + plotW * (i + 0.5) / 10; }
        function yOf(db) { return padT + plotH * (12 - db) / 24; }
        function dbAt(y) { return Math.max(-12, Math.min(12, Math.round((12 - (y - padT) / plotH * 24) * 2) / 2)); }

        // dB grid
        Repeater {
            model: [12, 6, 0, -6, -12]
            Item {
                required property int modelData
                y: board.yOf(modelData); width: board.width
                Rectangle { x: board.padL; width: board.plotW; height: 1; color: modelData === 0 ? Theme.muted : Theme.line; opacity: modelData === 0 ? 0.6 : 1 }
                T { x: 10; y: -9; width: 36; height: 18; horizontalAlignment: Text.AlignRight; text: (modelData > 0 ? "+" : "") + modelData + " dB"; font.pixelSize: 10; color: Theme.muted }
            }
        }
        // the curve: the real response of the ten filters (as PipeWire runs them), the area under it tinted
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: 0; strokeColor: "transparent"
                fillColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                PathPolyline { path: [Qt.point(board.padL, board.yOf(0))].concat(curve.points, [Qt.point(board.padL + board.plotW, board.yOf(0))]) }
            }
            ShapePath {
                strokeWidth: 3; strokeColor: Theme.accent; fillColor: "transparent"
                capStyle: ShapePath.FlatCap; joinStyle: ShapePath.RoundJoin
                PathPolyline { path: curve.points }
            }
        }
        QtObject {
            id: curve
            // RBJ biquads at 48 kHz: bq_lowshelf at 32 Hz (Q 0.7), bq_peaking in between (Q 1.0), bq_highshelf at 16 kHz (Q 0.7), as bin/hc-music sets them
            function gainAt(f, bands) {
                const fs = 48000;
                let db = 0;
                for (let i = 0; i < 10; i++) {
                    const g = bands[i];
                    if (!g) continue;
                    const f0 = page.eq.freqs ? page.eq.freqs[i] : 32 * Math.pow(2, i);
                    const A = Math.pow(10, g / 40), w0 = 2 * Math.PI * f0 / fs, cs = Math.cos(w0), sn = Math.sin(w0);
                    let b0, b1, b2, a0, a1, a2;
                    if (i === 0 || i === 9) {
                        const al = sn / (2 * 0.7), sq = 2 * Math.sqrt(A) * al, lo = i === 0;
                        const sgn = lo ? 1 : -1;
                        b0 = A * ((A + 1) - sgn * (A - 1) * cs + sq);
                        b1 = sgn * 2 * A * ((A - 1) - sgn * (A + 1) * cs);
                        b2 = A * ((A + 1) - sgn * (A - 1) * cs - sq);
                        a0 = (A + 1) + sgn * (A - 1) * cs + sq;
                        a1 = -sgn * 2 * ((A - 1) + sgn * (A + 1) * cs);
                        a2 = (A + 1) + sgn * (A - 1) * cs - sq;
                    } else {
                        const al = sn / (2 * 1.0);
                        b0 = 1 + al * A; b1 = -2 * cs; b2 = 1 - al * A;
                        a0 = 1 + al / A; a1 = -2 * cs; a2 = 1 - al / A;
                    }
                    const w = 2 * Math.PI * f / fs, c1 = Math.cos(w), s1 = Math.sin(w), c2 = Math.cos(2 * w), s2 = Math.sin(2 * w);
                    const nr = b0 + b1 * c1 + b2 * c2, ni = -(b1 * s1 + b2 * s2);
                    const dr = a0 + a1 * c1 + a2 * c2, di = -(a1 * s1 + a2 * s2);
                    db += 10 * Math.log10((nr * nr + ni * ni) / (dr * dr + di * di));
                }
                return Math.max(-15, Math.min(15, db));
            }
            // x is log frequency: band i sits at the middle of its column, one octave per column
            readonly property var points: {
                const b = page.eq.bands, pts = [], n = 160;
                for (let k = 0; k <= n; k++) {
                    const u = -0.5 + 10 * k / n;
                    pts.push(Qt.point(board.padL + board.plotW * (u + 0.5) / 10, Math.max(board.padT - 6, Math.min(board.padT + board.plotH + 6, board.yOf(gainAt(32 * Math.pow(2, u), b))))));
                }
                return pts;
            }
        }
        // one handle per band: drag anywhere in its column
        Repeater {
            model: 10
            Item {
                id: band
                required property int index
                readonly property real db: page.eq.bands[index]
                x: board.padL + board.plotW * index / 10; y: 0
                width: board.plotW / 10; height: board.height
                Rectangle { visible: bm.containsMouse || bm.pressed; x: width / 2 - 0.5 + parent.width / 2 - width / 2; anchors.horizontalCenter: parent.horizontalCenter
                    y: board.padT; width: 1; height: board.plotH; color: Theme.line }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: board.yOf(band.db) - height / 2
                    width: bm.pressed ? 18 : 14; height: width
                    color: Theme.fg; border.width: 3; border.color: Theme.accent
                    Behavior on width { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
                    Behavior on y { enabled: !bm.pressed; NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                }
                T { visible: bm.containsMouse || bm.pressed; anchors.horizontalCenter: parent.horizontalCenter; y: board.yOf(band.db) - 32
                    text: (band.db > 0 ? "+" : "") + band.db.toFixed(1); font.pixelSize: 11; font.weight: Font.Medium }
                T { anchors.horizontalCenter: parent.horizontalCenter; y: board.height - board.padB + 14; text: page.labels[band.index]; font.pixelSize: 12
                    color: bm.containsMouse || bm.pressed ? Theme.fg : Theme.muted }
                T { anchors.horizontalCenter: parent.horizontalCenter; y: board.height - board.padB + 30; text: "Hz"; font.pixelSize: 9; color: Theme.muted; visible: band.index === 0 }
                MouseArea {
                    id: bm
                    anchors.fill: parent
                    hoverEnabled: true; preventStealing: true
                    cursorShape: Qt.SizeVerCursor
                    function put(y) {
                        const b = page.eq.bands.slice();
                        const v = board.dbAt(y);
                        if (b[band.index] === v) return;
                        b[band.index] = v;
                        Music.eqBands(b);
                    }
                    onPressed: m => put(m.y)
                    onPositionChanged: m => { if (pressed) put(m.y); }
                    onDoubleClicked: { const b = page.eq.bands.slice(); b[band.index] = 0; Music.eqBands(b); }
                    onWheel: w => { const b = page.eq.bands.slice(); b[band.index] = Math.max(-12, Math.min(12, b[band.index] + (w.angleDelta.y > 0 ? 0.5 : -0.5))); Music.eqBands(b); }
                }
            }
        }
    }
    Row {
        x: 10; spacing: 8
        Btn { h: 32; icon: "arrow-clockwise"; text: "Reset to flat"; onClicked: Music.eqSet({ preset: "Flat" }) }
        T { height: 32; leftPadding: 8; font.pixelSize: 12; color: Theme.muted
            text: "Drag a band, scroll on it, or double click to flatten it. Louder bands lower the rest, so nothing clips." }
    }
}
