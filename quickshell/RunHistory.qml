pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Commands run from the launcher's RUN mode, newest first (50 kept).
Singleton {
    id: root
    property var items: []
    function add(cmd) {
        root.items = [cmd].concat(root.items.filter(c => c !== cmd)).slice(0, 50);
        file.setText(JSON.stringify(root.items));
    }
    FileView {
        id: file
        path: Theme.stateDir + "/run-history.json"
        printErrors: false
        onLoaded: { try { root.items = JSON.parse(text()); } catch (e) {} }
    }
}
