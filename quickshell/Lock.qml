pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

// Lock state and the password check (PAM "login", like ly).
Singleton {
    id: root
    property bool locked: false
    property string password: ""
    property bool busy: false
    property string error: ""
    property string host: ""
    FileView { path: "/etc/hostname"; onLoaded: root.host = text().trim() }

    function lock() { root.password = ""; root.error = ""; Shell.close(); root.locked = true; }
    function submit() {
        if (root.busy || root.password === "") return;
        root.busy = true;
        root.error = "";
        pam.start();
    }

    PamContext {
        id: pam
        config: "login"
        onPamMessage: { if (responseRequired) respond(root.password); }
        onCompleted: result => {
            root.busy = false;
            if (result === PamResult.Success) { root.locked = false; root.password = ""; }
            else { root.error = "Wrong password, try again"; root.password = ""; }
        }
        onError: e => { root.busy = false; root.error = "Couldn't check the password (PAM error)"; root.password = ""; }
    }
}
