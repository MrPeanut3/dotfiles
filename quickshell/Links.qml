import QtQuick

// Names you can click, comma separated (a song's artists): each opens its page.
Row {
    id: root
    property var people: []                 // [{ name, uri }]
    property var app
    property bool hot: false                // the row is hovered: names read a little brighter
    property int size: 12
    clip: true
    Repeater {
        model: root.people
        Row {
            required property var modelData
            required property int index
            T { text: modelData.name; font.pixelSize: root.size; font.underline: lm.containsMouse
                color: lm.containsMouse || root.hot ? Theme.fg : Theme.muted
                MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.app && modelData.uri) root.app.open({ kind: modelData.uri.startsWith("spotify:show") ? "show" : "artist", uri: modelData.uri, name: modelData.name }) } }
            T { visible: index < root.people.length - 1; text: ", "; font.pixelSize: root.size; color: Theme.muted }
        }
    }
}
