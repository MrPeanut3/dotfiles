import QtQuick

// A thin divider in the quiet line colour. Horizontal by default; set `vertical: true` for a vertical one.
Rectangle {
    property bool vertical: false
    color: Theme.line
    implicitHeight: vertical ? 0 : Theme.rule
    implicitWidth: vertical ? Theme.rule : 0
}
