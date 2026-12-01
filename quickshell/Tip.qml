import QtQuick
import Quickshell

// A small tooltip under `target`, shown after hovering it for a moment. Fades and drops in.
PopupWindow {
    id: tip
    property Item target
    property string text: ""
    property bool show: false
    readonly property bool wanted: show && text !== ""
    anchor.item: target
    anchor.rect.x: target ? target.width / 2 - width / 2 : 0
    anchor.rect.y: target ? target.height + Theme.gap / 2 + 2 : 0
    implicitWidth: label.implicitWidth + 20
    implicitHeight: 28
    color: "transparent"
    visible: false

    onWantedChanged: if (wanted) delay.restart(); else { delay.stop(); box.opacity = 0; hideLater.restart(); }
    Timer { id: delay; interval: 550; onTriggered: { hideLater.stop(); tip.visible = true; box.opacity = 1; } }
    Timer { id: hideLater; interval: Theme.fast; onTriggered: if (!tip.wanted) tip.visible = false }

    Rectangle {
        id: box
        anchors.fill: parent
        radius: Theme.radiusSm
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.94)
        border.width: Theme.outlineW; border.color: Theme.outline
        opacity: 0
        y: opacity * 0 + (1 - opacity) * -4
        Behavior on opacity { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        T { id: label; anchors.centerIn: parent; text: tip.text; font.pixelSize: 12 }
    }
}
