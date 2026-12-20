import QtQuick
import QtQuick.Effects
import qs

// A small desktop with the look as it is set: wallpaper, bar, a focused window in front of an unfocused one. Everything is drawn at
// `k` of its real size, a little larger where it would be too small to see (corners, outlines).
Rectangle {
    id: d
    property string picture: ""
    readonly property var win: Appearance.windows
    readonly property real k: width / 760
    readonly property real round: win.round * k
    color: Theme.bg
    border.width: 1; border.color: Theme.line
    clip: true

    Image { id: wall; anchors.fill: parent; anchors.margins: 1; source: d.picture ? "file://" + d.picture : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 900
        opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.slow } } }

    component Bars: Column {            // lines of text
        property var sizes: []
        property color ink: Theme.muted
        spacing: 7 * d.k
        Repeater { model: parent.sizes; Rectangle { required property real modelData; width: modelData * d.k; height: 6 * d.k; color: parent.ink; opacity: 0.75 } }
    }
    component Win: Item {
        id: w
        property bool front: false
        default property alias inside: body.data
        readonly property real solid: front ? 1 : 1 - d.win.inactive
        RectangularShadow {
            visible: d.win.shadow; anchors.fill: parent; offset.y: 5 * d.k; blur: 26 * d.k; radius: d.round
            color: Qt.rgba(0, 0, 0, w.front ? 0.6 : 0.4)
        }
        // what is behind, blurred; cut to the window's corners
        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: cut; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
            Item {
                visible: w.solid < 1
                anchors.fill: parent; clip: true
                ShaderEffectSource { anchors.fill: parent; sourceItem: wall; sourceRect: Qt.rect(w.x - wall.x, w.y - wall.y, w.width, w.height)
                    layer.enabled: d.win.blur; layer.effect: MultiEffect { autoPaddingEnabled: false; blurEnabled: true; blur: 0.7; blurMax: 24 } }
            }
            Rectangle { anchors.fill: parent; color: Theme.bg; opacity: w.solid; Behavior on opacity { NumberAnimation { duration: Theme.med } } }
            Item { id: body; anchors.fill: parent; opacity: w.solid }
        }
        Rectangle { id: cut; anchors.fill: parent; radius: d.round; layer.enabled: true; visible: false }
        Rectangle { anchors.fill: parent; radius: d.round; color: "transparent"; border.width: Math.max(1, 2 * d.k)
            border.color: w.front ? Theme.outline : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.35) }
    }

    Win {                               // unfocused: a file manager
        x: 60 * d.k; y: 92 * d.k; width: 380 * d.k; height: 262 * d.k
        Rectangle { width: 92 * d.k; height: parent.height; color: Theme.raised }
        Bars { x: 14 * d.k; y: 22 * d.k; sizes: [52, 40, 58, 46, 36] }
        Grid {
            x: 112 * d.k; y: 22 * d.k; columns: 4; spacing: 14 * d.k
            Repeater { model: 12; Rectangle { required property int index; width: 48 * d.k; height: 44 * d.k; color: index % 5 === 1 ? Theme.accent : Theme.hover } }
        }
        T { x: 14 * d.k; y: parent.height - height - 10 * d.k; text: "Inactive"; font.pixelSize: 10; color: Theme.muted }
    }
    Win {                               // focused: something with buttons and text
        front: true
        x: 300 * d.k; y: 168 * d.k; width: 400 * d.k; height: 210 * d.k
        T { x: 20 * d.k; y: 14 * d.k; text: "Active window"; font.pixelSize: 12; font.weight: Font.Medium }
        Bars { x: 20 * d.k; y: 48 * d.k; sizes: [300, 250, 320, 180] }
        Rectangle { x: 20 * d.k; y: 112 * d.k; width: 360 * d.k; height: 8 * d.k; color: Theme.hover; Rectangle { width: parent.width * 0.62; height: parent.height; color: Theme.accent } }
        Row {
            x: 20 * d.k; y: parent.height - height - 18 * d.k; spacing: 10 * d.k
            Rectangle { width: yes.implicitWidth + 20; height: 24; color: Theme.accent; T { id: yes; anchors.centerIn: parent; text: "Accent"; font.pixelSize: 11; font.weight: Font.Medium; color: Theme.accentFg } }
            Rectangle { width: no.implicitWidth + 20; height: 24; color: Theme.raised; border.width: 1; border.color: Theme.line; T { id: no; anchors.centerIn: parent; text: "Button"; font.pixelSize: 11 } }
        }
    }
    Rectangle {                         // the bar
        x: 10 * d.k; y: 10 * d.k; width: parent.width - 20 * d.k; height: 34 * d.k
        color: Theme.surface; border.width: 1; border.color: Theme.outline
        Rectangle { x: 12 * d.k; anchors.verticalCenter: parent.verticalCenter; width: 12 * d.k; height: width; color: Theme.accent }
        T { x: 34 * d.k; height: parent.height; text: "Desktop"; font.pixelSize: 9 }
        T { anchors.right: parent.right; anchors.rightMargin: 12 * d.k; height: parent.height; text: Qt.formatTime(new Date(), "hh:mm"); font.pixelSize: 9 }
    }
}
