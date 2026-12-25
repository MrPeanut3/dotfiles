import QtQuick

// A floating panel: square, see-through (Hyprland blurs what's behind), off-white outline all round.
// Children go inside, `inset` px in from the outline, so rows can have highlights of their own.
Rectangle {
    id: p
    property color ruleColor: Theme.outline
    property int inset: 6
    default property alias content: inner.data
    readonly property int edge: 2 * (inset + Theme.outlineW)    // width (or height) the border and inset take
    color: Theme.surface
    radius: Theme.radius
    border.width: Theme.outlineW
    border.color: p.ruleColor

    Item { id: inner; x: p.edge / 2; y: x; width: p.width - p.edge; height: p.height - p.edge }
}
