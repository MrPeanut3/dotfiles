import QtQuick
import Quickshell
import Quickshell.Wayland

// The wallpaper, drawn by the shell on the background layer. A new one cross-fades over the old.
PanelWindow {
    id: w
    required property var modelData
    screen: modelData
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "hc-wallpaper"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: Theme.bg

    readonly property string src: Wallpapers.of(w.modelData.name) ? "file://" + Wallpapers.of(w.modelData.name) : ""
    property bool flip: false     // which of the two images is in front
    onSrcChanged: {
        const back = flip ? a : b;
        back.source = src;
    }
    Component.onCompleted: a.source = src

    Pic { id: a; z: w.flip ? 0 : 1; onReady: if (w.flip) w.flip = false }
    Pic { id: b; z: w.flip ? 1 : 0; onReady: if (!w.flip) w.flip = true }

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
