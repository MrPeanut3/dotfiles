import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Where the colours come from (the wallpaper, or picked by hand), the wallpaper, and how windows look and move.
// A small desktop at the top shows the result; everything applies to the real one as well.
Page {
    id: page
    title: "Appearance"
    hint: "Colours, wallpaper, window effects and animations"
    live: true
    wide: 1000
    corner: Btn { visible: Appearance.changed && !Appearance.broken; icon: "arrow-clockwise"; text: "Restore defaults"; onClicked: Prefs.show(sure) }

    readonly property var c: Appearance.colours
    readonly property bool custom: Appearance.custom
    readonly property bool narrow: width < 800
    readonly property string screen: where.value
    readonly property string wall: Wallpapers.of(Wallpapers.primary)       // the one that makes the colours
    readonly property var presets: Library.colours
    Component.onCompleted: Library.reload()

    function hex(q) { const f = n => ("0" + Math.round(n * 255).toString(16)).slice(-2); return "#" + f(q.r) + f(q.g) + f(q.b); }
    function isColour(s) { return String(s).charAt(0) === "#"; }
    // the picture of a wallpaper: the library's, or the one inside a pack
    function pictureOf(path) { const i = Library.find(path); return i ? i.thumb : /\.(asciiwall|garden)$/.test(path) ? path + "/source.png" : Looks.isVideo(path) ? "" : path; }
    // the first time, start from the colours that are there now
    function useCustom() { Appearance.set("colours", c.accent ? { source: "custom" } : { source: "custom", accent: wallSet.colours ? wallSet.colours.accent : hex(Theme.accent), base: Theme.bg.hslLightness > 0.5 ? "light" : "dark" }); }

    // ---- the two sets of colours, for their cards ----
    component Palette: Process {
        id: maker
        property var colours: null
        property var args: []
        property bool again: false
        function look() { if (!args.length) return; if (running) { again = true; return; } command = ["python3", Quickshell.shellDir + "/../bin/palette.py"].concat(args); running = true; }
        onArgsChanged: look()
        stdout: StdioCollector { onStreamFinished: { try { maker.colours = JSON.parse(text); } catch (e) {} } }
        onExited: if (again) { again = false; look(); }
    }
    Palette { id: wallSet; args: page.wall ? [/\.(asciiwall|garden)$/.test(page.wall) ? page.wall + "/source.png" : page.wall] : [] }
    Palette { id: ownSet; args: page.c.accent ? ["--custom", page.c.accent, page.c.base] : [] }
    Connections { target: Appearance; function onApplied() { wallSet.look(); } }       // dark or light changed

    Rectangle {
        visible: Appearance.error !== ""
        width: parent.width; height: wrong.height + 20; color: Theme.raised; border.width: 1; border.color: Theme.accent
        T { id: wrong; x: 14; y: 10; width: parent.width - 28; wrapMode: Text.WordWrap; text: Appearance.error + (Appearance.broken ? ". Fix or delete the file to change settings here." : "") }
    }

    // ---------------- preview, and where the colours come from ----------------
    component Source: Rectangle {
        id: s
        property string title
        property string hint
        property bool on: false
        property var colours: null
        signal clicked()
        color: on ? Theme.hover : sm.containsMouse ? Theme.hover : Theme.raised
        border.width: on ? 2 : 1; border.color: on ? Theme.accent : Theme.line
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Rectangle {                     // which one is picked
            x: 16; y: 17; width: 16; height: 16; color: "transparent"; border.width: 2; border.color: s.on ? Theme.accent : Theme.muted
            Rectangle { anchors.centerIn: parent; width: 8; height: 8; color: Theme.accent; scale: s.on ? 1 : 0; Behavior on scale { NumberAnimation { duration: Theme.med; easing.type: Easing.OutBack } } }
        }
        T { x: 44; y: 14; height: 22; width: parent.width - 58; elide: Text.ElideRight; text: s.title; font.pixelSize: 14; font.weight: Font.Medium }
        T { x: 44; y: 36; height: 18; width: parent.width - 58; elide: Text.ElideRight; text: s.hint; font.pixelSize: 11; color: Theme.muted }
        Row {
            id: strip
            x: 16; width: parent.width - 32; height: 30; anchors.bottom: parent.bottom; anchors.bottomMargin: 16
            Repeater {
                model: ["bg", "muted", "accent", "outline", "fg"]
                Rectangle { required property string modelData; width: strip.width / 5; height: strip.height; color: s.colours ? s.colours[modelData] : "transparent"
                    border.width: 1; border.color: Theme.line; Behavior on color { ColorAnimation { duration: Theme.med } } }
            }
        }
        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: s.clicked() }
    }
    Flow {
        width: parent.width; spacing: 14
        DeskPreview { id: desk; width: page.narrow ? parent.width : Math.round(parent.width * 0.54); height: Math.round(width * 0.54); picture: page.pictureOf(page.wall) }
        Grid {
            readonly property int side: page.narrow ? parent.width : parent.width - desk.width - 14
            columns: page.narrow ? 2 : 1; spacing: 14
            Source { width: page.narrow ? (parent.side - 14) / 2 : parent.side; height: page.narrow ? 112 : (desk.height - 14) / 2
                title: "From wallpaper"; hint: "Updates with every new wallpaper"; on: !page.custom; colours: wallSet.colours; onClicked: if (page.custom) Appearance.set("colours", { source: "wallpaper" }) }
            Source { width: page.narrow ? (parent.side - 14) / 2 : parent.side; height: page.narrow ? 112 : (desk.height - 14) / 2
                title: "Custom"; hint: "Stays the same with any wallpaper"; on: page.custom; colours: ownSet.colours || wallSet.colours; onClicked: if (!page.custom) page.useCustom() }
        }
    }

    // a colour to pick; `more` opens the picker
    component Swatch: Rectangle {
        id: w
        property color tint
        property bool on: false
        property string icon: ""
        signal clicked()
        width: 26; height: 26; color: tint
        border.width: on ? 2 : 1; border.color: on ? Theme.fg : Theme.line
        Rectangle { visible: w.on; anchors.fill: parent; anchors.margins: 2; color: "transparent"; border.width: 2; border.color: Theme.bg }
        scale: wm.pressed ? 0.9 : wm.containsMouse ? 1.1 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast } }
        Icon { visible: w.icon !== ""; anchors.centerIn: parent; name: w.icon; size: 13; color: w.tint.hslLightness > 0.55 ? "#000000" : "#ffffff" }
        MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: w.clicked() }
    }
    // a few options next to each other
    component Pick: Row {
        id: p
        property var options: []
        property var value
        signal picked(var value)
        spacing: 4
        Repeater { model: p.options; Btn { required property var modelData; text: modelData[1]; on: p.value === modelData[0]; onClicked: if (!on) p.picked(modelData[0]) } }
    }
    Group {
        title: "Colours"
        Line {
            visible: !page.custom
            title: "Theme"; hint: "Automatic follows the brightness of the wallpaper"
            Pick { options: [["auto", "Automatic"], ["dark", "Dark"], ["light", "Light"]]; value: page.c.mode; onPicked: v => Appearance.set("colours", { mode: v }) }
        }
        Line {
            visible: page.custom
            title: "Accent colour"; hint: page.narrow ? "" : "Buttons, selections and highlights"
            Repeater { model: page.presets
                Swatch { required property var modelData; tint: modelData[1]; on: page.c.accent === modelData[1]; onClicked: Appearance.set("colours", { accent: modelData[1] }) } }
            Swatch { readonly property bool own: !page.presets.some(x => x[1] === page.c.accent)
                tint: own && page.c.accent ? page.c.accent : Theme.bg; on: own; icon: own ? "pencil-simple" : "plus"; onClicked: Prefs.show(picker, { what: "accent", title: "Accent colour", from: page.c.accent }) }
        }
        Line {
            visible: page.custom
            title: "Background"; hint: page.narrow ? "" : "Dark and Light are tinted with the accent"
            Pick { options: [["dark", "Dark"], ["light", "Light"], ["#000000", "Black"]]; value: page.c.base; onPicked: v => Appearance.set("colours", { base: v }) }
            Swatch { readonly property bool own: page.isColour(page.c.base) && page.c.base !== "#000000"
                tint: own ? page.c.base : Theme.bg; on: own; icon: own ? "pencil-simple" : "plus"; onClicked: Prefs.show(picker, { what: "base", title: "Background", from: own ? page.c.base : page.hex(Theme.bg) }) }
        }
    }

    // ---------------- wallpaper ----------------
    Group {
        title: "Wallpaper"
        Line {
            title: "Display"; hint: Quickshell.screens.length < 2 ? "" : page.screen === Wallpapers.primary ? "Colours are taken from this display" : "Colours are taken from " + Wallpapers.primary
            Choice { id: where; width: page.narrow ? 180 : 240; start: Quickshell.screens.some(s => s.name === Wallpapers.primary) ? Wallpapers.primary : Quickshell.screens[0].name
                options: Quickshell.screens.map(s => [s.name, (s.model ? s.model + " (" + s.name + ")" : s.name)]); onPicked: v => value = v }
        }
        Item {
            width: parent.width; height: thumbs.height + 28
            Rule { x: 14; width: parent.width - 28 }
            Grid {
                id: thumbs
                x: 14; y: 14
                readonly property int across: Math.max(3, Math.floor((parent.width - 28 + 8) / 158))
                readonly property real w: (parent.width - 28 - 8 * (across - 1)) / across
                readonly property string current: Wallpapers.of(page.screen)
                columns: across; spacing: 8
                Repeater {
                    // two rows: the ones marked for quick access first; the last place leads to all of them
                    model: Library.items.slice().sort((a, b) => b.quick - a.quick).slice(0, thumbs.across * 2 - 1)
                    Rectangle {
                        id: th
                        required property var modelData
                        readonly property bool on: thumbs.current === modelData.path
                        width: thumbs.w; height: Math.round(width * 0.5625); color: Theme.hover
                        Image { anchors.fill: parent; source: "file://" + th.modelData.thumb; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize.width: 320
                            opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.med } } }
                        Rectangle { anchors.fill: parent; color: "transparent"; border.width: th.on ? 3 : tm.containsMouse ? 2 : 1; border.color: th.on ? Theme.accent : tm.containsMouse ? Theme.fg : Theme.line }
                        Rectangle { visible: th.on; anchors.right: parent.right; width: 20; height: 20; color: Theme.accent; Icon { anchors.centerIn: parent; name: "check"; size: 12; color: Theme.accentFg } }
                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!th.on) Wallpapers.set(page.screen, th.modelData.path) }
                    }
                }
                Rectangle {
                    width: thumbs.w; height: Math.round(width * 0.5625); color: am.containsMouse ? Theme.hover : "transparent"; border.width: 1; border.color: Theme.line
                    Column { anchors.centerIn: parent; spacing: 6
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "palette"; size: 18 }
                        T { text: "Wallpaper Studio"; font.pixelSize: 11 } }
                    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Shell.openStudio(page.screen) }
                }
            }
        }
    }

    // ---------------- windows ----------------
    readonly property var w: Appearance.windows
    readonly property var m: Appearance.motion
    Group {
        title: "Windows"
        Line { title: "Inactive window transparency"; Amount { value: page.w.inactive; from: 0; to: 0.5; step: 0.01; say: v => Math.round(v * 100) + " %"; onMoved: v => Appearance.set("windows", { inactive: Math.round(v * 100) / 100 }) } }
        Line { title: "Corner radius"; Amount { value: page.w.round; from: 0; to: 20; step: 1; say: v => v + " px"; onMoved: v => Appearance.set("windows", { round: v }) } }
        Line { title: "Background blur"; hint: "Disable to improve performance"; Toggle { on: page.w.blur; onToggled: Appearance.set("windows", { blur: !on }) } }
        Line { title: "Window shadows"; Toggle { on: page.w.shadow; onToggled: Appearance.set("windows", { shadow: !on }) } }
    }
    Group {
        title: "Animations"
        Line { title: "Enable animations"; hint: "Windows, menus and panels"; Toggle { on: page.m.on; onToggled: Appearance.set("motion", { on: !on }) } }
        Line { title: "Animation speed"; off: !page.m.on; Amount { value: page.m.speed; from: 0.5; to: 2; step: 0.1; say: v => v.toFixed(1) + "×"; onMoved: v => Appearance.set("motion", { speed: Math.round(v * 10) / 10 }) } }
    }

    // ---------------- popups ----------------
    Component {
        id: picker
        Sheet {
            id: pk
            property string what
            property string from
            property string now: from
            wide: 340
            hint: what === "base" ? "Very bright or dark enough for readable text: in-between colours are adjusted." : ""
            function put(v) { now = v; const o = {}; o[what] = v; Appearance.set("colours", o); }
            ColourPicker { width: parent.width; value: pk.from; onPicked: v => pk.put(v) }
            buttons: [
                Btn { text: "Cancel"; onClicked: { if (pk.now !== pk.from) pk.put(pk.before); Prefs.hide(); } },
                Btn { text: "Done"; on: true; onClicked: Prefs.hide() }
            ]
            property string before: from
            Component.onCompleted: before = page.c[what]
        }
    }
    Component {
        id: sure
        Sheet {
            title: "Restore defaults?"
            hint: "Colours follow the wallpaper again, and windows and animations go back to their defaults. The wallpaper stays."
            buttons: [ Btn { text: "Cancel"; onClicked: Prefs.hide() }, Btn { text: "Restore"; on: true; onClicked: { Appearance.reset(); Prefs.hide(); } } ]
        }
    }
}
