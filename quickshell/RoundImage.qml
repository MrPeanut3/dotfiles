import QtQuick
import QtQuick.Effects

// An image cropped to fill, with rounded corners; fades in once loaded.
Item {
    id: r
    property alias source: img.source
    property int radius: Theme.radiusSm
    property size sourceSize: Qt.size(width * 2, height * 2)
    Image {
        id: img
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: r.sourceSize
        visible: false
    }
    Rectangle { id: mask; anchors.fill: parent; radius: r.radius; layer.enabled: true; visible: false }
    MultiEffect {
        anchors.fill: parent
        source: img
        maskEnabled: true
        maskSource: mask
        opacity: img.status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.med } }
    }
}
