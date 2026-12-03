import QtQuick
import Quickshell
import Quickshell.Wayland

// The wallpaper, drawn by the shell on the background layer. A new one cross-fades over the old.
// An image is drawn as an image; a folder ending in .asciiwall is an ASCII wallpaper (AsciiWall.qml), one ending in .garden
// a live flower (Garden.qml, settings made by bin/hc-garden).
PanelWindow {
    id: w
    required property var modelData
    screen: modelData
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "hc-wallpaper"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: Theme.bg

    readonly property string path: Wallpapers.of(w.modelData.name)
    readonly property bool ascii: path.endsWith(".asciiwall")
    readonly property bool garden: path.endsWith(".garden")
    readonly property string src: path && !ascii && !garden ? "file://" + path : ""
    property bool flip: false     // which of the two images is in front
    onSrcChanged: {
        if (!src) return;       // an ASCII wallpaper covers the images, which stay as they were
        const back = flip ? a : b;
        back.source = src;
    }
    Component.onCompleted: a.source = src

    Pic { id: a; z: w.flip ? 0 : 1; onReady: if (w.flip) w.flip = false }
    Pic { id: b; z: w.flip ? 1 : 0; onReady: if (!w.flip) w.flip = true }

    // The ASCII wallpaper stays loaded while it fades out (AsciiWall fades itself in and out, also between two packs)
    property bool lingering: false
    onAsciiChanged: { lingering = !ascii; if (!ascii) drop.restart(); else drop.stop(); }
    Timer { id: drop; interval: 1100; onTriggered: w.lingering = false }
    Loader {
        anchors.fill: parent
        z: 2
        active: w.ascii || w.lingering
        sourceComponent: AsciiWall { pack: w.ascii ? w.path : ""; screenName: w.modelData.name }
    }

    Loader {
        anchors.fill: parent
        z: 3
        active: w.garden
        sourceComponent: GardenWall { folder: w.path }
    }

    component Pic: Image {
        signal ready()
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize.width: w.width
        sourceSize.height: w.height
        opacity: z === 1 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
        onStatusChanged: if (status === Image.Ready) ready()
    }
}
