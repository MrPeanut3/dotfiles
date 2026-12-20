import QtQuick
import qs

// Keys drawn as little keycaps.
Row {
    id: c
    property var keys: []
    spacing: 4
    Repeater {
        model: c.keys
        Rectangle {
            required property string modelData
            width: k.implicitWidth + 16; height: 28
            color: Theme.hover; border.width: 1; border.color: Theme.line
            T { id: k; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 11; font.weight: Font.Medium }
        }
    }
}
