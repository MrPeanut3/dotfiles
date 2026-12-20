import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper Studio: a real window (movable, Super+C closes it) that manages every wallpaper. Design: design/wallpaper-studio/spec.md.
FloatingWindow {
    id: win
    title: "Wallpaper Studio"
    implicitWidth: 1240
    implicitHeight: 780
    minimumSize: Qt.size(960, 600)
    color: Theme.bg
    onVisibleChanged: if (!visible) Shell.studio = false

    property string page: "normal"           // normal, fractals, garden, settings
    property string monitor: Shell.studioScreen
    property string making: ""              // "fractal" or "garden": that page shows its maker instead of its library
    property string repaint: ""             // ... changing this one
    readonly property string section: page === "fractals" ? "fractal" : page === "garden" ? "garden" : "wallpaper"
    readonly property bool library: (page === "normal" || page === "fractals" || page === "garden") && making !== section
    function make(path) { repaint = path; making = section; }
    function made(saved) { making = ""; repaint = ""; Library.reload(); if (saved) browser.selected = saved; }
    Component.onCompleted: { importer.running = true; browser.focusSearch(); }

    // gardens made in the old picker move into the library, then the library is read; gardens without a picture get one
    Process {
        id: importer
        command: [Quickshell.env("HOME") + "/.local/bin/hc-garden", "import"]
        onExited: Library.reload()
    }
    Item {
        width: 1; height: 1; clip: true
        GardenShots {}
        Rectangle { anchors.fill: parent; color: Theme.bg }
    }

    function openOld() { Shell.show("picker", win.monitor); }
    function apply(path) { Wallpapers.set(win.monitor, path); }

    // ---- top bar ----
    Row {
        x: 12; y: 10; spacing: 6
        Repeater {
            model: [["normal", "Normal"], ["fractals", "Fractals"], ["garden", "Garden"]]
            Btn { required property var modelData; h: 32; text: modelData[1]; on: win.page === modelData[0]; onClicked: win.page = modelData[0] }
        }
        // on the Fractals and Garden libraries
        Item { visible: newFractal.visible; width: 14; height: 32 }
        Btn { id: newFractal; visible: win.library && win.section !== "wallpaper"; h: 32; text: win.section === "garden" ? "+ New garden" : "+ New fractal"; on: true; onClicked: win.make("") }
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 12; y: 10; spacing: 6
        T { height: 32; text: "Monitor"; color: Theme.muted; font.pixelSize: 12 }
        Repeater {
            model: Quickshell.screens
            Btn { required property var modelData; h: 32; text: modelData.name; on: win.monitor === modelData.name; onClicked: win.monitor = modelData.name }
        }
        Item { width: 10; height: 32 }
        Btn { h: 32; text: "Settings"; on: win.page === "settings"; onClicked: win.page = "settings" }
    }
    Rectangle { x: 0; y: 52; width: parent.width; height: 1; color: Theme.line }

    Item {
        id: body
        x: 0; y: 53; width: parent.width; height: parent.height - y

        // ---- Normal (images and live wallpapers) and Fractals (the generated ones): a library, with the picked one's details on the right ----
        Item {
            anchors.fill: parent
            visible: win.library
            WallBrowser {
                id: browser
                x: 4; y: 8; width: parent.width - side.width - 12; height: parent.height - 16
                marking: true
                kind: win.section
                current: Wallpapers.of(win.monitor)
                onActivated: path => win.apply(path)
                onDismissed: Shell.studio = false
            }
            Rectangle { anchors.right: side.left; width: 1; height: parent.height; color: Theme.line }
            WallDetails {
                id: side
                anchors.right: parent.right; width: 400; height: parent.height
                item: browser.selectedItem
                monitor: win.monitor
                section: win.section
                onOpenOld: win.openOld()
                onRepaint: path => win.make(path)
            }
        }
        // each maker is there while it is being used (switching tabs loses nothing)
        Loader {
            anchors.fill: parent
            active: win.making === "fractal"
            visible: win.page === "fractals"
            sourceComponent: FractalMaker {
                monitor: win.monitor
                editing: win.repaint
                onFinished: saved => win.made(saved)
            }
        }
        Loader {
            anchors.fill: parent
            active: win.making === "garden"
            visible: win.page === "garden"
            sourceComponent: GardenMaker {
                monitor: win.monitor
                editing: win.repaint
                onFinished: saved => win.made(saved)
            }
        }

        // ---- Settings ----
        Column {
            visible: win.page === "settings"
            x: 24; y: 16; width: parent.width - 48; spacing: 12
            T { text: "Fractal"; font.pixelSize: 16; font.weight: Font.Medium }
            T { text: "Effects of the ASCII wallpapers and the screen saver. Changes apply at once."; color: Theme.muted; font.pixelSize: 12 }
            EffectsPage { width: parent.width }
        }
    }
    // a newly set wallpaper may be a newly made one: read the folder again when the window gets used
    Connections { target: Wallpapers; function onByScreenChanged() { Library.reload(); } }
}
