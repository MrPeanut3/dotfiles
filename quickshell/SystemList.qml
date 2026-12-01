import QtQuick
import Quickshell

// All stats with a bar each; the bars glide as the numbers change. Clicking a row opens the app that
// manages it ("Open btop ›" shows on hover).
Column {
    id: root
    spacing: 2
    readonly property var apps: ({
        cpu: ["kitty", "-e", "btop"], ram: ["kitty", "-e", "btop"], gpu: ["kitty", "-e", "nvtop"],
        disk: ["missioncenter"], net: ["nm-connection-editor"]
    })
    readonly property var opens: ({ cpu: "btop", ram: "btop", gpu: "nvtop", disk: "Mission Center", net: "connections" })

    Item {
        width: root.width; height: 40
        T { x: 10; height: 40; text: "System"; font.pixelSize: 14; font.weight: Font.Medium }
    }
    Repeater {
        model: Stats.keys
        Item {
            id: s
            required property string modelData
            readonly property bool hover: mouse.containsMouse
            width: root.width; height: 58
            Pill { anchors.fill: parent; hot: s.hover }
            Row {
                x: 10; y: 6; height: 20; spacing: 8
                Icon { name: Stats.icon(s.modelData); size: 16; anchors.verticalCenter: parent.verticalCenter; color: Theme.muted }
                T { height: 20; text: Stats.name(s.modelData); font.weight: Font.Medium }
            }
            T { anchors.right: parent.right; anchors.rightMargin: 10; y: 6; height: 20; font.weight: Font.Medium
                text: s.modelData !== "cpu" && !Stats.now[s.modelData] ? "n/a" : Stats.pct(s.modelData) + "%" }
            Meter { x: 10; y: 30; width: parent.width - 20; height: 6; value: Stats.pct(s.modelData) }
            T { x: 10; y: 38; height: 16; font.pixelSize: 11; color: Theme.muted; text: Stats.detail(s.modelData)
                width: parent.width - 20 - open.width - 8; elide: Text.ElideRight }
            T { id: open; anchors.right: parent.right; anchors.rightMargin: 10; y: 38; height: 16; font.pixelSize: 11
                text: "Open " + root.opens[s.modelData] + " ›"; color: Theme.fg
                opacity: s.hover ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } } }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { Quickshell.execDetached(root.apps[s.modelData]); Shell.close(); }
            }
        }
    }
}
