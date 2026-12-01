pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The emoji list (data/emoji.tsv: char, name, group), from Unicode's emoji-test.txt.
Singleton {
    id: root
    property var list: []
    FileView {
        path: Qt.resolvedUrl("data/emoji.tsv")
        onLoaded: root.list = text().split("\n").filter(l => l).map(l => { const f = l.split("\t"); return { char: f[0], name: f[1], group: f[2] }; })
    }
}
