import QtQuick

// The screenshot tools, inside the bar while Print is active: what to capture (one of three), then
// copy / save toggles and edit, or when recording (Shift+Print) computer sound and microphone. Pills like the
// bar cells.
Row {
    id: r
    height: Theme.bar
    spacing: 2
    readonly property var cells: ["REGION", "WINDOW", "SCREEN"].concat(Shot.video ? ["SOUND", "MIC"] : ["COPY", "SAVE", "EDIT"])
    readonly property var names: ({ REGION: "Region", WINDOW: "Window", SCREEN: "Screen", COPY: "Copy", SAVE: "Save", EDIT: "Edit", SOUND: "Sound", MIC: "Mic" })
    readonly property var icons: ({ REGION: "selection", WINDOW: "app-window", SCREEN: "monitor", COPY: "copy", SAVE: "floppy-disk", EDIT: "pencil-simple",
        SOUND: Record.sound ? "speaker-high" : "speaker-x", MIC: Record.mic ? "microphone" : "microphone-slash" })
    Repeater {
        model: r.cells
        Item {
            id: c
            required property string modelData
            required property int index
            readonly property bool on: modelData === Shot.mode || (modelData === "COPY" && Shot.copy) || (modelData === "SAVE" && Shot.save)
                || (modelData === "SOUND" && Record.sound) || (modelData === "MIC" && Record.mic)
            width: 92 + (index === 3 ? 14 : 0); height: Theme.bar
            Rule { visible: c.index === 3; x: 6; y: 9; vertical: true; height: Theme.bar - 18 }
            Pill { x: c.index === 3 ? 14 : 0; y: 4; width: 92; height: Theme.bar - 8; on: c.on; hot: m.containsMouse }
            Row {
                x: (c.index === 3 ? 14 : 0) + (92 - width) / 2; height: Theme.bar; spacing: 6
                Icon { name: r.icons[c.modelData]; size: 16; anchors.verticalCenter: parent.verticalCenter; color: c.on ? Theme.accentFg : Theme.fg }
                T { height: parent.height; text: r.names[c.modelData]; font.pixelSize: 12; font.weight: Font.Medium; color: c.on ? Theme.accentFg : Theme.fg }
            }
            MouseArea {
                id: m
                x: c.index === 3 ? 14 : 0; width: 92; height: Theme.bar
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (c.index < 3) Shot.mode = c.modelData;
                    else if (c.modelData === "COPY") Shot.copy = !Shot.copy;
                    else if (c.modelData === "SAVE") Shot.save = !Shot.save;
                    else if (c.modelData === "SOUND") Record.sound = !Record.sound;
                    else if (c.modelData === "MIC") Record.mic = !Record.mic;
                    else Shot.editNext = true;
                }
            }
        }
    }
}
