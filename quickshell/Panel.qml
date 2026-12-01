import QtQuick

// A floating panel: square, see-through (Hyprland blurs what's behind), off-white outline all round.
// Children go inside, `inset` px in from the outline, so rows can have highlights of their own.
// `sides` is kept for old callers and ignored.
Rectangle {
    id: p
    property string sides: ""
    property color ruleColor: Theme.outline
    property int inset: 6
    default property alias content: inner.data
    readonly property int t: inset + Theme.outlineW
    readonly property int r: inset + Theme.outlineW
    readonly property int b: inset + Theme.outlineW
    readonly property int l: inset + Theme.outlineW
    readonly property int edge: 2 * (inset + Theme.outlineW)    // width (or height) the border and inset take
    color: Theme.surface
    radius: Theme.radius
    border.width: Theme.outlineW
    border.color: p.ruleColor

    Item { id: inner; x: p.l; y: p.t; width: p.width - p.l - p.r; height: p.height - p.t - p.b }
}
