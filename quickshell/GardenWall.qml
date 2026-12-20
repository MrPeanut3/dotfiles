// A garden wallpaper: the flower on black, with the settings of its folder (<wallpaper folder>/Garden/<name>.garden), followed live.
import QtQuick
import Quickshell.Io

Rectangle {
    id: root
    property string folder: ""
    color: "#000000"
    FileView {
        path: root.folder ? root.folder + "/settings.json" : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { flower.settings = JSON.parse(text()); } catch (e) {} }
    }
    GardenFlower { id: flower; anchors.fill: parent }
}
