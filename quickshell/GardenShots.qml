import QtQuick
import Quickshell
import Quickshell.Io

// Takes the picture (preview.png) of every garden in the library that has none: ones moved in from the old picker or set there, and ones
// changed outside the Studio. The still flower, as the Studio's Save takes it. Kept behind something: it has to be drawn to be grabbed.
Item {
    id: root
    width: 640; height: 360
    readonly property var todo: Library.items.filter(i => i.kind === "garden" && !i.thumb.endsWith("/preview.png")).map(i => i.path)
    property var tried: []                  // once each, so a broken one is not tried for ever
    property string doing: ""
    property bool atlases: false
    property bool took: false
    onTodoChanged: next()
    onAtlasesChanged: next()

    function next() {
        if (doing || !atlases) return;
        const p = todo.find(x => tried.indexOf(x) < 0);
        if (!p) { if (took) { took = false; Library.reload(); } return; }
        tried = tried.concat([p]);
        doing = p;
    }
    function done() { doing = ""; Qt.callLater(next); }

    Process {
        running: true
        command: [Quickshell.env("HOME") + "/.local/bin/hc-garden", "atlas"]
        onExited: code => { if (code === 0) root.atlases = true; }
    }
    FileView {
        path: root.doing ? root.doing + "/settings.json" : ""
        printErrors: false
        onLoaded: { try { flower.settings = JSON.parse(text()); shot.restart(); } catch (e) { root.done(); } }
        onLoadFailed: root.done()
    }
    Timer {
        id: shot
        interval: 600                       // the still flower needs a moment to be drawn with these settings
        onTriggered: {
            const f = root.doing;
            if (!flower.grabToImage(r => { r.saveToFile(f + "/preview.png"); root.took = true; root.done(); })) root.done();
        }
    }
    GardenFlower { id: flower; anchors.fill: parent; frozen: true }
}
