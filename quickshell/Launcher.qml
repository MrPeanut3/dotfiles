import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// The launcher: floats in the middle of the screen, a little above centre. 6 modes, switched with Tab,
// a click on the tabs below, or a prefix:  Apps   Run >   Windows @   Emoji :   Calc =   Clipboard "
// Apps show their icons. The list grows and shrinks smoothly to its results, and the highlight glides.
// The wheel scrolls past the first 8 results; a double click opens a row (a single click only picks it).
PanelWindow {
    id: win
    screen: Shell.targetScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hc-launcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true }
    margins.top: screen ? Math.round(screen.height * 0.16) : 160
    implicitWidth: 640
    // The window is always as tall as the biggest list and only the panel inside glides: a layer window
    // that resizes gets drawn stretched by Hyprland's layer animation for a few frames (recorded
    // 2026-11-30: squished list, a grey strip left below). Clicks below the panel go through.
    implicitHeight: 56 + maxRows * rowH + 8 + 44 + panel.edge
    mask: Region { item: panel }
    color: "transparent"

    readonly property var modes: ["APPS", "RUN", "WINDOWS", "EMOJI", "CALC", "CLIP"]
    readonly property var prefixes: ({ ">": "RUN", "@": "WINDOWS", ":": "EMOJI", "=": "CALC", "\"": "CLIP" })
    readonly property int maxRows: 8
    readonly property int rowH: 44
    readonly property var names: ({ APPS: "Apps", RUN: "Run", WINDOWS: "Windows", EMOJI: "Emoji", CALC: "Calc", CLIP: "Clipboard" })
    readonly property var hints: ({ APPS: "Search apps", RUN: "Run a command", WINDOWS: "Find a window", EMOJI: "Search emoji", CALC: "Type a sum", CLIP: "Search the clipboard" })
    property string mode: Shell.launcherMode
    property int sel: 0
    property var rows: []        // { name, sub, right, run: function }
    property int total: 0

    HyprlandFocusGrab { active: true; windows: Shell.grabWindows(win); onCleared: Shell.close() }

    function setMode(m) { win.mode = m; Shell.launcherMode = m; win.sel = 0; win.update(); }
    function cycle(d) { setMode(modes[(modes.indexOf(mode) + d + modes.length) % modes.length]); }
    function run(i) {
        const r = rows[i];
        if (!r) return;
        Shell.close();
        r.run();
    }
    // without the shell's own memory setting (bin/hc-shell), which Blender would follow too
    function start(command, dir) { Quickshell.execDetached({ command, workingDirectory: dir || "", environment: { MALLOC_CONF: null } }); }
    function appIcon(cls) {
        const e = cls ? DesktopEntries.heuristicLookup(cls) : null;
        return e && e.icon ? e.icon : "";
    }
    function score(hay, q) {
        hay = (hay || "").toLowerCase();
        if (!q) return 1;
        if (hay === q) return 4;
        if (hay.startsWith(q)) return 3;
        if (hay.indexOf(" " + q) >= 0) return 2;
        return hay.indexOf(q) >= 0 ? 1 : 0;
    }

    function update() {
        const q = input.text.trim().toLowerCase();
        let out = [];
        if (mode === "APPS") {
            const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay);
            win.total = apps.length;
            out = apps.map(a => ({ a, s: Math.max(score(a.name, q) * 2, score(a.genericName, q), score((a.keywords || []).join(" "), q)) }))
                .filter(x => x.s > 0)
                .sort((x, y) => y.s - x.s || x.a.name.localeCompare(y.a.name))
                .map(x => ({ name: x.a.name, sub: x.a.genericName || "", right: "", icon: x.a.icon || "", run: () => win.start(x.a.command, x.a.workingDirectory) }));
        } else if (mode === "RUN") {
            const cmd = input.text.trim();
            const hist = RunHistory.items.filter(h => !q || h.toLowerCase().indexOf(q) >= 0);
            win.total = RunHistory.items.length;
            if (cmd) out.push({ name: cmd, sub: "Enter runs it", right: "", run: () => { RunHistory.add(cmd); win.start(["sh", "-c", cmd]); } });
            out = out.concat(hist.filter(h => h !== cmd).map(h => ({ name: h, sub: "", right: "", run: () => { RunHistory.add(h); win.start(["sh", "-c", h]); } })));
        } else if (mode === "WINDOWS") {
            const wins = Windows.items;
            win.total = wins.length;
            out = wins.filter(w => !q || score(w.cls + " " + w.title, q) > 0)
                .map(w => ({ name: w.cls, sub: w.title, right: w.where, icon: win.appIcon(w.cls), run: () => Windows.focus(w.address) }));
        } else if (mode === "EMOJI") {
            win.total = Emoji.list.length;
            if (q) {
                for (const e of Emoji.list) {
                    const s = score(e.name, q);
                    if (s > 0) out.push({ s, name: e.char, sub: e.name, right: "", run: () => Quickshell.execDetached(["wl-copy", e.char]) });
                    if (out.length > 400) break;
                }
                out.sort((x, y) => y.s - x.s);
            } else {
                out = Emoji.list.slice(0, 40).map(e => ({ name: e.char, sub: e.name, right: "", run: () => Quickshell.execDetached(["wl-copy", e.char]) }));
            }
        } else if (mode === "CALC") {
            win.total = 0;
            calc.ask(input.text.trim());
            out = calc.rows;
        } else if (mode === "CLIP") {
            win.total = Clip.items.length;
            out = Clip.items.filter(c => !q || c.text.toLowerCase().indexOf(q) >= 0)
                .map(c => ({ name: c.name, sub: c.sub, right: "", run: () => Clip.copy(c.id) }));
        }
        win.rows = out;
        win.sel = Math.min(win.sel, Math.max(0, out.length - 1));
    }

    Component.onCompleted: { Clip.refresh(); Windows.refresh(); update(); }
    Connections { target: Clip; function onItemsChanged() { if (win.mode === "CLIP") win.update(); } }
    Connections { target: DesktopEntries.applications; ignoreUnknownSignals: true; function onValuesChanged() { if (win.mode === "APPS") win.update(); } }
    Connections { target: Windows; function onItemsChanged() { if (win.mode === "WINDOWS") win.update(); } }
    Connections { target: Emoji; function onListChanged() { if (win.mode === "EMOJI") win.update(); } }

    // CALC: qalc, a moment after typing stops
    QtObject {
        id: calc
        property var rows: []
        property string pending: ""
        function ask(e) { pending = e; if (!e) { rows = []; return; } t.restart(); }
        function row(name, sub) { return { name, sub, right: "", run: () => Quickshell.execDetached(["wl-copy", name]) }; }
    }
    Timer { id: t; interval: 120; onTriggered: { qalc.command = ["qalc", "-t", "+u8", calc.pending]; qalc.running = true; } }
    Process {
        id: qalc
        stdout: StdioCollector {
            onStreamFinished: {
                const res = text.trim().split("\n").pop() || "";
                const rows = [];
                if (res && res !== calc.pending) {
                    rows.push(calc.row(res, "Enter copies it"));
                    const n = Number(res);
                    if (Number.isInteger(n) && Math.abs(n) < 2 ** 52) {
                        rows.push(calc.row((n < 0 ? "-0x" : "0x") + Math.abs(n).toString(16), "hex"));
                        rows.push(calc.row((n < 0 ? "-0b" : "0b") + Math.abs(n).toString(2), "binary"));
                    }
                }
                calc.rows = rows;
                if (win.mode === "CALC") { win.rows = rows; win.sel = 0; }
            }
        }
    }

    Panel {
        id: panel
        readonly property int target: 56 + (win.rows.length ? Math.min(win.rows.length, win.maxRows) * win.rowH + 8 : 0) + 44 + edge
        width: win.width
        height: target
        Behavior on height { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        clip: true

        // search row: icon, query (with a hint while empty), count
        Item {
            id: top
            width: parent.width; height: 56
            Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: "magnifying-glass"; size: 20; color: Theme.muted }
            TextInput {
                id: input
                x: 44; width: parent.width - x - count.width - 24; height: 56
                verticalAlignment: TextInput.AlignVCenter
                font.family: Theme.font; font.pixelSize: 18
                color: Theme.fg; selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                clip: true
                focus: true
                cursorDelegate: Rectangle {
                    width: 2; height: 22; radius: 0; color: Theme.accent; y: (input.height - 22) / 2 - input.topPadding
                    visible: input.cursorVisible
                }
                T { anchors.fill: parent; text: win.hints[win.mode] + "…"; font.pixelSize: 18; color: Theme.muted; visible: input.text === "" }
                onTextChanged: {
                    if (text.length === 1 && win.prefixes[text] && win.mode === "APPS") {
                        const m = win.prefixes[text]; text = ""; win.setMode(m); return;
                    }
                    win.sel = 0; win.update();
                }
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) { Shell.close(); e.accepted = true; }
                    else if (e.key === Qt.Key_Tab) { win.cycle(1); e.accepted = true; }
                    else if (e.key === Qt.Key_Backtab) { win.cycle(-1); e.accepted = true; }
                    else if (e.key === Qt.Key_Down) { win.sel = Math.min(win.sel + 1, win.rows.length - 1); e.accepted = true; }
                    else if (e.key === Qt.Key_Up) { win.sel = Math.max(win.sel - 1, 0); e.accepted = true; }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { win.run(win.sel); e.accepted = true; }
                    else if (e.key === Qt.Key_Backspace && text === "" && win.mode !== "APPS") { win.setMode("APPS"); e.accepted = true; }
                }
            }
            T {
                id: count
                anchors.right: parent.right; anchors.rightMargin: 12; height: 56
                font.pixelSize: 12; color: Theme.muted
                text: win.total ? win.rows.length + " of " + win.total : ""
            }
        }

        // results
        ListView {
            id: list
            y: 56
            width: parent.width
            height: Math.min(win.rows.length, win.maxRows) * win.rowH
            model: win.rows
            currentIndex: win.sel
            clip: true
            interactive: false
            highlightFollowsCurrentItem: true
            highlightMoveDuration: Theme.fast
            highlightMoveVelocity: -1
            highlight: Rectangle { radius: Theme.radiusSm; color: Theme.accent; width: list.width; height: win.rowH }
            // keyboard moves keep the pick in view; not while the wheel is gliding (hover picks rows then)
            onCurrentIndexChanged: if (!wheel.scrolling) positionViewAtIndex(currentIndex, ListView.Contain)
            WheelScroll { id: wheel; view: list; step: win.rowH }
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                // dark text only while the gliding highlight is actually behind the row: following win.sel
                // made the text fade through the highlight's own grey and vanish (recorded 2026-11-30)
                readonly property bool on: list.highlightItem ? Math.abs(list.highlightItem.y - row.y) < win.rowH / 2 : index === win.sel
                readonly property bool hasIcon: !!row.modelData.icon
                width: list.width; height: win.rowH
                Image {
                    id: appIcon
                    visible: row.hasIcon
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    width: 24; height: 24; sourceSize: Qt.size(48, 48)
                    source: row.hasIcon ? Quickshell.iconPath(row.modelData.icon, "application-x-executable") : ""
                    asynchronous: true
                }
                T { id: nm; x: row.hasIcon ? 46 : 14; height: win.rowH; text: row.modelData.name; font.pixelSize: win.mode === "EMOJI" ? 20 : 14
                    font.weight: Font.Medium; fade: false
                    color: row.on ? Theme.accentFg : Theme.fg
                    width: Math.min(implicitWidth, list.width - x - 14 - rt.width); elide: Text.ElideRight }
                T { x: nm.x + nm.width + 12; height: win.rowH; text: row.modelData.sub; width: list.width - x - rt.width - 26; font.pixelSize: 12; fade: false
                    elide: Text.ElideRight; color: row.on ? Qt.rgba(Theme.accentFg.r, Theme.accentFg.g, Theme.accentFg.b, 0.75) : Theme.muted }
                T { id: rt; anchors.right: parent.right; anchors.rightMargin: 14; height: win.rowH; text: row.modelData.right
                    font.pixelSize: 11; fade: false; color: row.on ? Theme.accentFg : Theme.muted }
                // hover or click picks the row, a double click opens it (Enter does too)
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onEntered: win.sel = row.index; onClicked: win.sel = row.index; onDoubleClicked: win.run(row.index) }
            }
        }

        // mode tabs, with an indicator that slides to the current one
        Item {
            id: tabs
            y: list.y + list.height + (win.rows.length ? 8 : 0)
            width: parent.width; height: 38
            readonly property real cw: width / win.modes.length
            Rule { width: parent.width; y: -4; visible: win.rows.length > 0 }
            Rectangle {
                x: win.modes.indexOf(win.mode) * tabs.cw + 2; y: 4
                width: tabs.cw - 4; height: 30; radius: Theme.radiusSm
                color: Theme.accentSoft
                Behavior on x { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
            }
            Repeater {
                model: win.modes
                Item {
                    id: cell
                    required property string modelData
                    required property int index
                    x: index * tabs.cw; width: tabs.cw; height: 38
                    T { anchors.centerIn: parent; text: win.names[cell.modelData]; font.pixelSize: 12; font.weight: Font.Medium
                        color: win.mode === cell.modelData || tm.containsMouse ? Theme.fg : Theme.muted }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { win.setMode(cell.modelData); input.forceActiveFocus(); } }
                }
            }
        }
    }
}
