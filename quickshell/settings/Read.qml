import QtQuick
import Quickshell.Io

// Runs a command that only reads something and gives its output. Never used to change anything.
Process {
    id: r
    property string out: ""
    property bool done: false
    running: true
    stdout: StdioCollector { onStreamFinished: { r.out = text; r.done = true; } }
}
