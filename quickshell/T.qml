import QtQuick

// Text in the shell's font. size 11/12/13/14/16; `label` = a quiet heading (medium weight, a touch smaller
// in the muted colour is up to the caller). Numbers are tabular, so counters and the clock don't jiggle.
Text {
    property bool label: false
    property bool fade: true       // colour changes fade; off where the text has to flip with something moving
    font.family: Theme.font
    font.pixelSize: 13
    font.weight: label ? Font.Medium : Font.Normal
    font.features: { "tnum": 1 }
    color: Theme.fg
    renderType: Text.NativeRendering
    verticalAlignment: Text.AlignVCenter
    Behavior on color { enabled: fade; ColorAnimation { duration: Theme.fast } }
}
