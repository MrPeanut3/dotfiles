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
    // an .asciiwall pack, or the ASCII version of an image (set in Wallpaper Studio)
    readonly property string pack: path.endsWith(".asciiwall") ? path : path && !path.endsWith(".garden") ? Looks.packOf(path) : ""
    readonly property bool ascii: pack !== ""
    readonly property bool garden: path.endsWith(".garden")
    // worked out from the path in one step: through `ascii` and `garden` it could for a moment be a pack's path, loaded as a picture
    readonly property string src: path && !/\.(asciiwall|garden)$/.test(path) && !Looks.isVideo(path) && !Looks.packOf(path) ? path : ""
    readonly property string movie: Looks.isVideo(path) ? path : ""
    property bool flip: false     // which of the two images is in front
    onSrcChanged: {
        if (!src) return;       // an ASCII wallpaper covers the images, which stay as they were
        const front = flip ? b : a, back = flip ? a : b;
        if (front.path === src) return;
        if (back.path === src && back.status === Image.Ready) flip = !flip;     // already loaded: it only comes to the front
        else back.path = src;
    }
    Component.onCompleted: a.path = src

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
        sourceComponent: AsciiWall { pack: w.pack; screenName: w.modelData.name }
    }

    // a video, plain or as ASCII. The screen saver covers it, so it stops decoding then.
    Loader {
        anchors.fill: parent
        z: 2.5
        active: w.movie !== "" && !Saver.active
        sourceComponent: Looks.group(w.movie, "ascii").on ? asciiMovie : plainMovie
    }
    Component { id: plainMovie; WallImage { sw: w.width; sh: w.height; path: w.movie; view: Looks.group(path, "view"); play: Looks.group(path, "play") } }
    Component { id: asciiMovie; VideoAscii { sw: w.width; sh: w.height; path: w.movie; view: Looks.group(path, "view"); play: Looks.group(path, "play"); ascii: Looks.group(path, "ascii") } }

    Loader {
        anchors.fill: parent
        z: 3
        active: w.garden
        sourceComponent: GardenWall { folder: w.path }
    }

    component Pic: WallImage {
        id: pic
        signal ready()
        sw: w.width; sh: w.height
        view: Looks.group(path, "view")
        opacity: z === 1 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
        onStatusChanged: if (status === Image.Ready) ready()
    }
}
