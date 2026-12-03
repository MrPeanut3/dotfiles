import QtQuick
import Quickshell
import Quickshell.Io

// The picked wallpaper in Wallpaper Studio: a live preview in the monitor's shape (drag it to move the picture), and everything that can be
// set for it. Changes are kept at once, and show on the desktop at once where the wallpaper is set.
Item {
    id: root
    property var item: null                 // from Library
    property string monitor: ""
    property string section: "wallpaper"    // the Studio page: "wallpaper", "fractal" or "garden"
    readonly property bool made: section !== "wallpaper"
    signal openOld()
    signal repaint(string path)
    property bool doomed: false             // "really delete?"
    Process { id: bin; onExited: code => { if (code === 0) Library.reload(); } }
    function remove() { doomed = false; bin.command = [Quickshell.env("HOME") + "/.local/bin/hc-ascii", "delete", path]; bin.running = true; }

    readonly property string path: item ? item.path : ""
    readonly property bool image: item !== null && !path.endsWith(".asciiwall") && !path.endsWith(".garden")
    readonly property var v: Looks.group(path, "view")
    readonly property var c: Looks.group(path, "colours")
    readonly property var a: Looks.group(path, "ascii")
    readonly property bool video: image && Looks.isVideo(path)       // (`image`: a file of yours, picture or video)
    readonly property var p: Looks.group(path, "play")
    readonly property bool asAscii: image && a.on
    readonly property bool baked: asAscii && !video                  // a converted picture: position and look no longer apply
    readonly property bool converting: Looks.busy === path
    readonly property var screen: { for (const s of Quickshell.screens) if (s.name === monitor) return s; return Quickshell.screens[0] || null; }
    property var palette: null

    function view(values) { Looks.set(path, "view", values); if (a.on && !video && (values.flipH !== undefined || values.flipV !== undefined || values.rotate !== undefined)) Looks.convert(path); }
    function colour(values) { Looks.set(path, "colours", values); }
    function ascii(values, again) { Looks.set(path, "ascii", values); if (again && !video) Looks.convert(path); }

    readonly property var stamp: item ? item.stamp : 0
    onStampChanged: refresh.restart()       // a changed garden or repainted fractal makes other colours
    onPathChanged: { doomed = false; palette = null; refresh.restart(); flick.contentY = 0; }
    Connections { target: Looks; function onSaved() { refresh.restart(); } }
    Timer { id: refresh; interval: 150; onTriggered: {
        if (!root.path) return;
        if (pal.running) { restart(); return; }
        pal.command = [Quickshell.env("HOME") + "/.local/bin/hc-palette", root.image ? root.path : root.path + "/source.png"];
        pal.running = true;
    } }
    Process { id: pal; stdout: StdioCollector { onStreamFinished: { try { root.palette = JSON.parse(text); } catch (e) { root.palette = null; } } } }

    component Head: T { font.pixelSize: 13; font.weight: Font.Medium; height: 26; verticalAlignment: Text.AlignBottom }
    component Choice: Flow {
        id: ch
        property var options: []            // [value, label]
        property var value
        signal picked(var value)
        width: parent.width; spacing: 4
        Repeater {
            model: ch.options
            Btn { required property var modelData; h: 28; text: modelData[1]; on: ch.value === modelData[0]; onClicked: ch.picked(modelData[0]) }
        }
    }
    component Knob: Row {
        id: k
        property string title
        property real from: 0
        property real to: 1
        property real step: 0.01
        property real value: 0
        property string shown
        signal moved(real v)
        width: parent.width; spacing: 8; height: 26
        T { width: 82; height: 26; text: k.title; font.pixelSize: 12; color: Theme.muted }
        Slider { width: k.width - 82 - 58 - 16; anchors.verticalCenter: parent.verticalCenter; from: k.from; to: k.to; step: k.step; value: k.value; onMoved: v => k.moved(v) }
        T { width: 58; height: 26; text: k.shown; font.pixelSize: 11; color: Theme.muted }
    }

    // ---- the preview stays at the top; the settings scroll under it ----
    Column {
        id: head
        visible: root.item !== null
        x: 16; y: 12; width: parent.width - 32; spacing: 8
        Rectangle {
            id: box
            readonly property real sw: root.screen ? root.screen.width : 1920
            readonly property real sh: root.screen ? root.screen.height : 1080
            readonly property real k: Math.min((parent.width - 2) / sw, 240 / sh)
            width: parent.width; height: Math.round(sh * k) + 2
            color: "#000000"; border.width: 1; border.color: Theme.line
            Item {
                anchors.centerIn: parent; width: Math.round(box.sw * box.k); height: Math.round(box.sh * box.k); clip: true
                WallImage {
                    visible: root.image && !root.asAscii
                    sw: box.sw; sh: box.sh; scale: box.k; transformOrigin: Item.TopLeft
                    path: root.image && !root.asAscii ? root.path : ""
                    view: root.v; play: root.p; quiet: true
                }
                Loader {
                    active: root.video && root.a.on
                    sourceComponent: VideoAscii {
                        sw: box.sw; sh: box.sh; scale: box.k; transformOrigin: Item.TopLeft
                        path: root.path; view: root.v; play: root.p; ascii: root.a; quiet: true
                        layer.enabled: true; layer.smooth: true             // characters shrunk this much would shimmer without it
                        layer.textureSize: Qt.size(Math.round(box.sw * box.k) * 2, Math.round(box.sh * box.k) * 2)
                    }
                }
                Image {
                    visible: !root.image || root.baked
                    anchors.fill: parent; asynchronous: true; cache: false; fillMode: Image.PreserveAspectCrop; sourceSize.width: 760
                    source: visible && root.item ? "file://" + root.item.thumb + "?" + root.item.stamp : ""
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: root.image && !root.baked
                    cursorShape: enabled ? Qt.SizeAllCursor : Qt.ArrowCursor
                    property point from
                    property point start
                    onPressed: e => { from = Qt.point(e.x, e.y); start = Qt.point(root.v.x, root.v.y); }
                    onPositionChanged: e => {
                        if (!pressed) return;
                        const cl = n => Math.max(-1, Math.min(1, n));
                        root.view({ x: cl(start.x + (e.x - from.x) / (width / 2)), y: cl(start.y + (e.y - from.y) / (height / 2)) });
                    }
                }
            }
            T { anchors.centerIn: parent; visible: root.converting; text: "Making the ASCII version…"; font.weight: Font.Medium }
        }
        Row {
            width: parent.width; spacing: 8
            T { width: parent.width - tagText.width - 8; elide: Text.ElideRight; text: root.item ? root.item.name : ""; font.pixelSize: 15; font.weight: Font.Medium; height: 22 }
            T { id: tagText; height: 22; visible: !root.made; text: root.item ? root.item.tags.map(t => t.toUpperCase()).join(" · ") : ""; color: Theme.muted; font.pixelSize: 11 }
        }
        Row {
            spacing: 8
            Btn { h: 32; text: "Set on " + root.monitor; on: true; onClicked: Wallpapers.set(root.monitor, root.path) }
            Btn { h: 32; text: root.item && root.item.quick ? "In quick access ✓" : "Add to quick access"; onClicked: Library.setQuick(root.path, !root.item.quick) }
        }
        Rectangle { width: parent.width; height: 1; color: Theme.line }
    }

    Flickable {
        id: flick
        visible: root.item !== null
        x: 16; y: head.y + head.height + 4; width: parent.width - 32; height: parent.height - y - 8
        contentHeight: all.height; clip: true; boundsBehavior: Flickable.StopAtBounds; interactive: false
        WheelHandler { onWheel: e => flick.contentY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), flick.contentY - e.angleDelta.y / 2)) }
        Column {
            id: all
            width: parent.width; spacing: 6

            T { visible: Looks.error !== ""; width: parent.width; wrapMode: Text.WordWrap; text: Looks.error; color: Theme.accent; font.pixelSize: 12 }

            Column {
                visible: root.video
                width: parent.width; spacing: 6
                Head { text: "Video" }
                Knob { title: "Speed"; from: 0.25; to: 3; step: 0.05; value: root.p.rate; shown: root.p.rate.toFixed(2) + "×"; onMoved: x => Looks.set(root.path, "play", { rate: x }) }
                Row {
                    spacing: 6
                    Btn { h: 28; text: root.p.mute ? "Muted" : "Sound on"; on: !root.p.mute; onClicked: Looks.set(root.path, "play", { mute: !root.p.mute }) }
                    Btn { h: 28; text: "Normal speed"; onClicked: Looks.set(root.path, "play", { rate: 1 }) }
                }
            }

            Column {
                visible: root.image
                width: parent.width; spacing: 6
                Head { text: "ASCII" }
                Row {
                    spacing: 4
                    Btn { h: 28; text: root.a.on ? "On" : "Off"; on: root.a.on; onClicked: root.ascii({ on: !root.a.on }, !root.a.on) }
                    T { height: 28; text: "Turn it into an ASCII wallpaper"; color: Theme.muted; font.pixelSize: 12; leftPadding: 6 }
                }
                Column {
                    visible: root.a.on
                    width: parent.width; spacing: 6
                    T { text: "Character size"; color: Theme.muted; font.pixelSize: 12 }
                    Choice { options: [["4x8", "Fine"], ["6x12", "Normal"], ["8x16", "Big"], ["12x24", "Huge"]]; value: root.a.cell; onPicked: x => root.ascii({ cell: x }, true) }
                    T { visible: !root.video; text: "Style"; color: Theme.muted; font.pixelSize: 12 }
                    Choice { visible: !root.video; options: [["match", "Shapes"], ["ramp", "Brightness"], ["symbols", "Symbols"], ["halftone", "Dots"]]; value: root.a.style; onPicked: x => root.ascii({ style: x }, true) }
                    Knob { title: "Brightness"; from: 0.5; to: 3; step: 0.05; value: root.a.gain; shown: root.a.gain.toFixed(2); onMoved: x => root.ascii({ gain: x }, false) }
                    Knob { visible: !root.video; title: "Movement"; from: 0; to: 0.6; step: 0.01; value: root.a.parallax; shown: root.a.parallax.toFixed(2); onMoved: x => root.ascii({ parallax: x }, false) }
                }
            }

            Column {
                visible: root.image
                width: parent.width; spacing: 6
                Head { text: "Position" }
                Choice { visible: !root.baked; options: [["fill", "Fill"], ["fit", "Fit"], ["stretch", "Stretch"], ["center", "Centre"]].concat(root.video ? [] : [["tile", "Tile"]]); value: root.v.mode; onPicked: x => root.view({ mode: x }) }
                Knob { visible: !root.baked; title: "Zoom"; from: 1; to: 4; step: 0.01; value: root.v.zoom; shown: root.v.zoom.toFixed(2) + "×"; onMoved: x => root.view({ zoom: x }) }
                Knob { visible: !root.baked; title: "Across"; from: -1; to: 1; step: 0.01; value: root.v.x; shown: Math.round(root.v.x * 100) + " %"; onMoved: x => root.view({ x: x }) }
                Knob { visible: !root.baked; title: "Up / down"; from: -1; to: 1; step: 0.01; value: root.v.y; shown: Math.round(root.v.y * 100) + " %"; onMoved: x => root.view({ y: x }) }
                Row {
                    spacing: 4
                    Btn { h: 28; text: "Flip ⇆"; on: root.v.flipH; onClicked: root.view({ flipH: !root.v.flipH }) }
                    Btn { h: 28; text: "Flip ⇅"; on: root.v.flipV; onClicked: root.view({ flipV: !root.v.flipV }) }
                    Btn { h: 28; text: "Rotate " + root.v.rotate + "°"; onClicked: root.view({ rotate: (root.v.rotate + 90) % 360 }) }
                }
                Column {
                    visible: !root.baked
                    width: parent.width; spacing: 6
                    Head { text: "Look" }
                    Knob { title: "Blur"; value: root.v.blur; shown: Math.round(root.v.blur * 100) + " %"; onMoved: x => root.view({ blur: x }) }
                    Knob { title: "Dim"; to: 0.9; value: root.v.dim; shown: Math.round(root.v.dim * 100) + " %"; onMoved: x => root.view({ dim: x }) }
                    Knob { title: "Saturation"; to: 2; value: root.v.sat; shown: Math.round(root.v.sat * 100) + " %"; onMoved: x => root.view({ sat: x }) }
                }
            }

            Head { text: "Colours it makes" }
            Row {
                Repeater {
                    model: ["bg", "fg", "muted", "accent", "onAccent"]
                    Rectangle { required property string modelData; width: all.width / 5; height: 28; color: root.palette ? root.palette[modelData] : Theme.raised; border.width: 1; border.color: Theme.line }
                }
            }
            Column {
                visible: root.image
                width: parent.width; spacing: 6
                T { text: "Accent"; color: Theme.muted; font.pixelSize: 12 }
                Flow {
                    width: parent.width; spacing: 6
                    Btn { h: 24; text: "Auto"; on: root.c.accent === ""; onClicked: root.colour({ accent: "" }) }
                    Repeater {
                        model: Library.colours
                        Rectangle {
                            id: sw
                            required property var modelData
                            width: 24; height: 24; color: modelData[1]
                            border.width: root.c.accent === modelData[1] ? 2 : 0; border.color: Theme.fg
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.colour({ accent: sw.modelData[1] }) }
                        }
                    }
                }
                Rectangle {
                    width: 130; height: 28; color: Theme.raised; border.width: 1; border.color: hex.activeFocus ? Theme.accent : Theme.line
                    TextInput { id: hex; anchors.fill: parent; anchors.margins: 6; verticalAlignment: TextInput.AlignVCenter; maximumLength: 7; selectByMouse: true
                        text: root.c.accent; color: Theme.fg; selectionColor: Theme.accent; font.pixelSize: 13
                        onAccepted: { const t = (text.charAt(0) === "#" ? text : "#" + text).toLowerCase(); if (/^#[0-9a-f]{6}$/.test(t)) root.colour({ accent: t }); } }
                    T { x: 8; height: parent.height; visible: hex.text === "" && !hex.activeFocus; text: "#rrggbb, Enter"; color: Theme.muted; font.pixelSize: 12 }
                }
                T { text: "Base"; color: Theme.muted; font.pixelSize: 12 }
                Choice { options: [["auto", "Auto"], ["dark", "Dark"], ["light", "Light"]]; value: root.c.base; onPicked: x => root.colour({ base: x }) }
            }

            Column {
                visible: root.made
                width: parent.width; spacing: 6
                Head { text: root.section === "garden" ? "This garden" : "This fractal" }
                Row {
                    spacing: 6
                    Btn { h: 30; text: root.section === "garden" ? "Change" : "Colours"; onClicked: root.repaint(root.path) }
                    Btn { h: 30; text: root.doomed ? "Really delete? (to the trash)" : "Delete"; on: root.doomed; onClicked: { if (root.doomed) root.remove(); else root.doomed = true; } }
                }
            }

            Item { width: 1; height: 6 }
            Btn {
                visible: root.image
                h: 28; text: "Reset position, look and colours"
                onClicked: { root.view(Looks.defaults.view); root.colour(Looks.defaults.colours); }
            }
            T { width: parent.width; wrapMode: Text.WordWrap; color: Theme.muted; font.pixelSize: 11
                visible: !root.made
                text: root.image ? "Your file is never changed. Deleting your own files is not in the Studio yet."
                    : "A finished ASCII pack: position and colours can be set on images. Recolouring and deleting are in the old picker." }
            Btn { visible: !root.made; text: "Old picker"; onClicked: root.openOld() }
        }
    }
    T { visible: root.item === null; anchors.centerIn: parent; color: Theme.muted; text: Library.error || (Library.loaded ? "No wallpaper matches" : "Reading…") }
}
