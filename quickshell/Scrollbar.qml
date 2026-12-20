import QtQuick

// The thin bar at the right edge of a scrolling list or page; drag it to scroll.
Rectangle {
    id: bar
    property Flickable view
    parent: view
    visible: view.contentHeight > view.height + 1
    readonly property real span: Math.max(1, view.contentHeight - view.height)
    x: view.width - width - 2
    width: drag.pressed || drag.containsMouse ? 6 : 3
    height: Math.max(28, view.height * view.height / Math.max(1, view.contentHeight))
    y: (view.height - height) * Math.max(0, Math.min(1, (view.contentY - view.originY) / span))
    color: drag.pressed ? Theme.fg : Theme.line
    Behavior on width { NumberAnimation { duration: Theme.fast } }
    MouseArea {
        id: drag
        anchors.fill: parent; anchors.margins: -4
        hoverEnabled: true
        property real grab: 0
        onPressed: m => grab = m.y
        onPositionChanged: m => {
            if (!pressed) return;
            const top = Math.max(0, Math.min(bar.view.height - bar.height, bar.y + m.y - grab));
            bar.view.contentY = bar.view.originY + top / Math.max(1, bar.view.height - bar.height) * bar.span;
        }
    }
}
