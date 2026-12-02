import QtQuick
import Quickshell
import Quickshell.Wayland

// One monitor of the screen saver (Saver.qml): black over every window, then the fractal, zooming in for ever.
PanelWindow {
    id: w
    required property var modelData
    screen: modelData
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hc-wallpaper"        // like the wallpaper: no blur, no pop-in animation
    WlrLayershell.keyboardFocus: modelData.name === Shell.focusedScreen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    property string pack: ""
    Component.onCompleted: pack = Saver.packFor(modelData.name)

    // input that was already on its way when the saver came up (the click on "Start now") doesn't end it
    property bool armed: false
    Timer { running: true; interval: 800; onTriggered: w.armed = true }
    function wake() { if (w.armed) Saver.stop(); }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0
        NumberAnimation on opacity { to: 1; duration: 900; easing.type: Easing.InOutQuad }
        AsciiWall { anchors.fill: parent; saver: true; pack: w.pack; screenName: w.modelData.name }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            cursorShape: Qt.BlankCursor
            property point from: Qt.point(-1, -1)       // where the pointer was first seen: a real move is a few pixels from there
            onPositionChanged: e => {
                if (!w.armed || from.x < 0) { from = Qt.point(e.x, e.y); return; }
                if (Math.abs(e.x - from.x) + Math.abs(e.y - from.y) > 8) w.wake();
            }
            onPressed: w.wake()
            onWheel: w.wake()
        }
        Item { focus: true; Keys.onPressed: w.wake() }
    }
}
