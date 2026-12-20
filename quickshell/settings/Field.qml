import QtQuick
import qs

// A line of text to type in; `secret` hides it behind dots.
Rectangle {
    id: f
    property alias text: input.text
    property string hint: ""
    property string icon: ""
    property bool secret: false
    signal accepted()
    readonly property bool typing: input.activeFocus
    function take() { input.forceActiveFocus(); }
    implicitHeight: 36
    color: Theme.raised
    border.width: 1; border.color: input.activeFocus ? Theme.accent : Theme.line
    Icon { visible: f.icon !== ""; x: 10; anchors.verticalCenter: parent.verticalCenter; name: f.icon; size: 15; color: Theme.muted }
    TextInput {
        id: input
        x: f.icon ? 34 : 10; width: parent.width - x - 10; height: parent.height
        verticalAlignment: TextInput.AlignVCenter
        font.family: Theme.font; font.pixelSize: 13
        color: Theme.fg; selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
        echoMode: f.secret ? TextInput.Password : TextInput.Normal
        clip: true
        onAccepted: f.accepted()
        T { anchors.fill: parent; text: f.hint; color: Theme.muted; visible: input.text === "" }
    }
}
