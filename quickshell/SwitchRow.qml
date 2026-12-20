import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Bluetooth, night light and do not disturb: three rounded tiles with an icon, a name and a short status.
// On = accent fill (fades in). Right click on Bluetooth opens Blueman.
Row {
    id: root
    height: 64
    spacing: 6
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property int connected: bt ? bt.devices.values.filter(d => d.connected).length : 0
    readonly property real tw: (width - 2 * spacing) / 3

    Switch {
        title: "Bluetooth"; icon: root.bt && root.bt.enabled ? "bluetooth" : "bluetooth-slash"; on: !!root.bt && root.bt.enabled
        status: !root.bt ? "No adapter" : !root.bt.enabled ? "Off" : root.connected ? root.connected + " connected" : "On"
        // an rfkill soft block stops BlueZ powering on, so lift it first
        onClicked: {
            if (!root.bt) return;
            if (root.bt.enabled) root.bt.enabled = false;
            else Quickshell.execDetached(["sh", "-c", "rfkill unblock bluetooth; for i in 1 2 3 4 5 6; do bluetoothctl power on && break; sleep 0.5; done"]);
        }
        onRightClicked: { Shell.close(); Quickshell.execDetached(["blueman-manager"]); }
    }
    Switch {
        title: "Night light"; icon: "moon-stars"; on: NightLight.wanted
        status: NightLight.on ? NightLight.kelvin + " K" : NightLight.wanted ? "From " + NightLight.clock(NightLight.sun.down) : "Off"
        onClicked: NightLight.toggle()
    }
    Switch {
        title: "Do not disturb"; icon: Shell.dnd ? "bell-slash" : "bell"; on: Shell.dnd
        status: Shell.dnd ? "No popups" : "Off"
        onClicked: Shell.setDnd(!Shell.dnd)
    }

    component Switch: Item {
        id: sw
        property string title
        property string status
        property string icon
        property bool on
        signal clicked()
        signal rightClicked()
        width: root.tw; height: root.height
        Rectangle {
            anchors.fill: parent; radius: Theme.radiusSm
            color: sw.on ? Theme.accent : m.containsMouse ? Theme.hover : Theme.raised
            Behavior on color { ColorAnimation { duration: Theme.med } }
            scale: m.pressed ? 0.95 : 1
            Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }
        }
        Icon { x: 10; y: 10; name: sw.icon; size: 18; color: sw.on ? Theme.accentFg : Theme.fg }
        T { x: 10; y: 31; height: 16; width: parent.width - 16; elide: Text.ElideRight; text: sw.title; font.pixelSize: 12; font.weight: Font.Medium
            color: sw.on ? Theme.accentFg : Theme.fg }
        T { x: 10; y: 46; height: 14; width: parent.width - 16; elide: Text.ElideRight; text: sw.status; font.pixelSize: 11
            color: sw.on ? Qt.rgba(Theme.accentFg.r, Theme.accentFg.g, Theme.accentFg.b, 0.75) : Theme.muted }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
            onClicked: e => e.button === Qt.RightButton ? sw.rightClicked() : sw.clicked() }
    }
}
