import QtQuick

// Brightness: one slider per screen (with more than one, an "All screens" slider on top sets them all
// alike), and night light under them. Opening it reads the screens again, in case a monitor's own
// buttons changed them.
Column {
    id: root
    spacing: 4
    Component.onCompleted: Brightness.refresh()

    Section { visible: Brightness.screens.length > 1; title: "All screens"; value: Brightness.percent; onMoved: v => Brightness.setAll(v) }
    Rule { visible: Brightness.screens.length > 1; width: root.width - 20; x: 10 }
    Repeater {
        model: Brightness.ids
        Section {
            required property string modelData
            readonly property var screen: Brightness.byId(modelData) || ({})
            title: screen.output || screen.name || ""
            note: screen.output ? screen.name : ""
            value: screen.percent || 0
            onMoved: v => Brightness.set(modelData, v)
        }
    }
    T { visible: !Brightness.available; x: 10; height: 40; text: "No screen here can change its brightness"; color: Theme.muted; font.pixelSize: 12 }
    Rule { width: root.width - 20; x: 10 }
    Item {
        width: root.width; height: 40
        Btn { x: 4; anchors.verticalCenter: parent.verticalCenter; icon: "moon-stars"; text: NightLight.on ? "Night light · " + NightLight.kelvin + " K" : "Night light"
            on: NightLight.on; onClicked: NightLight.toggle() }
    }

    // [sun] name  (model)            45%
    //       [=========o-------------]
    component Section: Item {
        id: sec
        property string title
        property string note: ""
        property int value
        signal moved(int v)
        width: root.width; height: 70
        T { id: name; x: 10; y: 8; height: 20; text: sec.title; font.pixelSize: 14; font.weight: Font.Medium }
        T { x: name.x + name.width + 8; y: 8; height: 20; text: sec.note; font.pixelSize: 12; color: Theme.muted
            width: Math.max(0, parent.width - x - 60); elide: Text.ElideRight }
        T { anchors.right: parent.right; anchors.rightMargin: 10; y: 8; height: 20; text: sec.value + "%"; font.weight: Font.Medium }
        Icon { x: 9; y: 41; size: 16; name: sec.value < 50 ? "sun-dim" : "sun"; color: Theme.fg }
        Level { x: 44; y: 34; width: parent.width - x - 12; value: sec.value; onMoved: v => sec.moved(v) }
    }
}
