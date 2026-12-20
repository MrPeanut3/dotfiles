import QtQuick

// A page of the Music window that scrolls as a whole (wheel glides, as everywhere in the shell), with a
// thin bar on the right while there's more than fits.
Flickable {
    id: page
    default property alias content: col.data
    property alias spacing: col.spacing
    contentHeight: col.implicitHeight + 40
    interactive: false
    clip: true
    WheelScroll { view: page; step: 110 }
    Column { id: col; x: 12; y: 16; width: page.width - 24; spacing: 28 }
    Scrollbar { view: page }
}
