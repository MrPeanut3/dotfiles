import QtQuick
import QtQuick.Effects
import QtMultimedia

// An image placed on a screen of size sw x sh the way its settings say (Looks, group "view"): the wallpaper itself, and the Studio's
// preview of it (the same item, scaled down).
Item {
    id: root
    property string path: ""
    property var view: Looks.defaults.view
    property real sw: 1920
    property real sh: 1080
    property var play: Looks.defaults.play
    property bool quiet: false              // the Studio's preview never makes a sound
    readonly property bool video: Looks.isVideo(path)
    readonly property int status: video ? (film.item && film.item.playing ? Image.Ready : Image.Loading) : img.status
    width: sw; height: sh
    clip: true

    readonly property bool turned: view.rotate % 180 !== 0
    readonly property bool tiled: view.mode === "tile" && !video
    readonly property real nw: video ? (film.item && film.item.sourceRect.width > 0 ? film.item.sourceRect.width : sw) : img.implicitWidth
    readonly property real nh: video ? (film.item && film.item.sourceRect.height > 0 ? film.item.sourceRect.height : sh) : img.implicitHeight
    readonly property real iw: Math.max(1, turned ? nh : nw)
    readonly property real ih: Math.max(1, turned ? nw : nh)

    readonly property real fit: view.mode === "fit" ? Math.min(sw / iw, sh / ih) : view.mode === "center" ? 1 : Math.max(sw / iw, sh / ih)
    readonly property real bw: (view.mode === "stretch" ? sw : iw * fit) * view.zoom
    readonly property real bh: (view.mode === "stretch" ? sh : ih * fit) * view.zoom

    Item {
        anchors.fill: parent
        layer.enabled: root.view.blur > 0 || root.view.sat !== 1
        layer.effect: MultiEffect { autoPaddingEnabled: false; blurEnabled: root.view.blur > 0; blur: root.view.blur; blurMax: 64; saturation: root.view.sat - 1 }
        // x, y: -1..1 across whatever room there is (what hangs over the screen, or the empty space beside the picture)
        Item {
            visible: !root.tiled
            x: (root.sw - width) / 2 + root.view.x * Math.abs(root.sw - width) / 2
            y: (root.sh - height) / 2 + root.view.y * Math.abs(root.sh - height) / 2
            width: root.bw; height: root.bh
            transform: Scale { origin.x: root.bw / 2; origin.y: root.bh / 2; xScale: root.view.flipH ? -1 : 1; yScale: root.view.flipV ? -1 : 1 }
            Image {
                id: img
                anchors.centerIn: parent
                width: root.turned ? parent.height : parent.width
                height: root.turned ? parent.width : parent.height
                rotation: root.view.rotate
                source: root.path && !root.video && !/\.(asciiwall|garden)$/.test(root.path) ? "file://" + root.path : ""
                asynchronous: true
                mipmap: true
                visible: !root.video
            }
            // a player only for a video: one alone loads FFmpeg and the GPU's decoder into the shell
            Loader {
                id: film
                anchors.centerIn: parent
                width: img.width; height: img.height
                rotation: root.view.rotate
                active: root.video
                sourceComponent: VideoOutput {
                    id: movie
                    readonly property bool playing: player.hasVideo
                    fillMode: VideoOutput.Stretch
                    MediaPlayer {
                        id: player
                        source: "file://" + root.path
                        loops: MediaPlayer.Infinite
                        playbackRate: root.play.rate
                        videoOutput: movie
                        audioOutput: AudioOutput { muted: root.quiet || root.play.mute }
                        onSourceChanged: player.play()
                        Component.onCompleted: player.play()
                    }
                }
            }
        }
        Image {
            visible: root.tiled
            source: root.tiled ? img.source : ""
            fillMode: Image.Tile
            readonly property real tw: Math.max(1, img.implicitWidth)
            readonly property real th: Math.max(1, img.implicitHeight)
            x: -tw * root.view.zoom * (1 - root.view.x / 2); y: -th * root.view.zoom * (1 - root.view.y / 2)
            width: root.sw / root.view.zoom + 2 * tw; height: root.sh / root.view.zoom + 2 * th
            scale: root.view.zoom; transformOrigin: Item.TopLeft
            horizontalAlignment: Image.AlignLeft; verticalAlignment: Image.AlignTop
        }
    }
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: root.view.dim }
}
