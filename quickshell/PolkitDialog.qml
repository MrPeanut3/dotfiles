import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit

// The polkit agent: when an app asks for admin rights, a dialog floats in the middle of the screen.
// A wrong password shakes the field and says so under it.
Scope {
    id: root
    PolkitAgent { id: agent }
    readonly property var flow: agent.flow

    LazyLoader {
        active: agent.isActive && !!root.flow
        PanelWindow {
            id: win
            screen: { for (const s of Quickshell.screens) if (s.name === Shell.focusedScreen) return s; return Quickshell.screens[0]; }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "hc-polkit"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: 480
            implicitHeight: panel.height
            color: "transparent"

            readonly property var flow: root.flow
            readonly property bool failed: !!flow && (flow.failed || flow.supplementaryIsError)
            property string typed: ""

            function submit() { if (flow && flow.isResponseRequired) { flow.submit(typed); typed = ""; } }
            function cancel() { if (flow) flow.cancelAuthenticationRequest(); }

            Panel {
                id: panel
                inset: 18
                width: 480
                height: col.height + edge
                focus: true
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.submit();
                    else if (e.key === Qt.Key_Escape) win.cancel();
                    else if (e.key === Qt.Key_Backspace) win.typed = win.typed.slice(0, -1);
                    else if (e.text && e.text.length === 1 && e.text.charCodeAt(0) >= 32) win.typed += e.text;
                    e.accepted = true;
                }

                Column {
                    id: col
                    width: parent.width
                    spacing: 6
                    Rectangle {
                        width: 44; height: 44; radius: 0; color: Theme.accentSoft
                        Icon { anchors.centerIn: parent; name: "lock"; size: 22 }
                    }
                    Item { width: 1; height: 4 }
                    T { text: "Authentication required"; font.pixelSize: 17; font.weight: Font.Medium }
                    T { width: parent.width; text: win.flow ? win.flow.message : ""; font.pixelSize: 13; wrapMode: Text.Wrap
                        color: Qt.tint(Theme.fg, Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.4)) }
                    T { width: parent.width; elide: Text.ElideRight; height: 18; font.pixelSize: 11; color: Theme.muted
                        text: "As " + (win.flow && win.flow.selectedIdentity ? win.flow.selectedIdentity.displayName || win.flow.selectedIdentity.toString() : Quickshell.env("USER"))
                            + " on " + Lock.host + " · " + (win.flow ? win.flow.actionId : "") }
                    Item { width: 1; height: 6 }
                    PasswordField {
                        width: parent.width
                        length: win.typed.length
                        error: win.failed && win.typed === "" ? (win.flow.supplementaryMessage || "Wrong password, try again") : ""
                    }
                    Row {
                        anchors.right: parent.right
                        spacing: 8
                        Btn { text: "Cancel"; h: 36; width: 100
                            Rectangle { anchors.fill: parent; radius: Theme.radiusSm; color: "transparent"; border.width: 1; border.color: Theme.line; z: -1 }
                            onClicked: win.cancel() }
                        Btn { text: "Authenticate"; h: 36; width: 130; on: true; onClicked: win.submit() }
                    }
                }
            }
        }
    }
}
