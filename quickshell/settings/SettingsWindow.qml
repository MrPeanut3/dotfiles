import QtQuick
import Quickshell
import qs

// Settings: a real window (movable, Super+C closes it). Tabs on the left, the page on the right, and one layer over both for every
// popup and dropdown (Prefs.show / Prefs.menu), so nothing opens a window of its own.
FloatingWindow {
    id: win
    title: "Settings"
    implicitWidth: Math.min(1290, (screen ? screen.width : 1920) - 80)
    implicitHeight: Math.min(840, (screen ? screen.height : 1080) - 120)
    // Hyprland opens a floating window at its minimum size, so that is the wanted size until it is there
    property bool placed: false
    minimumSize: placed ? Qt.size(Math.min(640, implicitWidth), Math.min(530, implicitHeight)) : Qt.size(implicitWidth, implicitHeight)
    Timer { interval: 600; running: win.visible; onTriggered: win.placed = true }
    color: Theme.bg
    // closed from outside (Super+C) with unsaved changes: it comes back and asks
    onVisibleChanged: {
        if (visible) return;
        if (Prefs.open && Prefs.dirty.length) Qt.callLater(Prefs.reopen); else Prefs.open = false;
    }
    Connections { target: Prefs; function onUnsaved() { Prefs.show(ask); } }
    // new display settings are only kept when someone can see them (Displays)
    Connections { target: Displays; function onTryingChanged() { if (Displays.trying) Prefs.show(keep); else if (Prefs.popup && Prefs.popup.component === keep) Prefs.hide(); } }
    Component {
        id: keep
        Sheet {
            id: k
            property bool answered: false
            title: "Keep these display settings?"
            hint: "Reverting to the previous settings in " + Displays.secs + " seconds."
            Component.onDestruction: if (!answered) Displays.revert()
            buttons: [ Btn { text: "Revert"; onClicked: Displays.revert() }, Btn { text: "Keep changes"; on: true; onClicked: { k.answered = true; Displays.keep(); } } ]
        }
    }
    Component {
        id: ask
        Sheet {
            title: "Save changes?"; hint: "There are unsaved changes in " + Prefs.dirty.join(" and ") + "."
            function leave() { Prefs.open = false; }
            buttons: [
                Btn { text: "Cancel"; onClicked: Prefs.hide() },
                Btn { text: "Discard"; onClicked: { Prefs.discard(); leave(); } },
                Btn { text: "Save"; on: true; onClicked: { const shown = Config.changed.indexOf("displays") >= 0; Prefs.save(); if (shown) Prefs.hide(); else leave(); } }
            ]
        }
    }

    readonly property bool slim: width < 840        // only the icons on the left
    readonly property var files: ({ internet: "InternetPage", bluetooth: "BluetoothPage", display: "DisplayPage", sound: "SoundPage", input: "InputPage",
                                    keybinds: "KeybindsPage", appearance: "AppearancePage", notifications: "NotificationsPage", power: "PowerPage",
                                    apps: "AppsPage", extras: "ExtrasPage", about: "AboutPage" })

    // back to what a page wants the keyboard for (Keybinds listens to every key), else to the window's own keys
    function refocus() { const k = page.item ? page.item.keyHome : null; (k || whole).forceActiveFocus(); }

    Item {
        id: whole
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Prefs.close()

        // ---- tabs ----
        Rectangle {
            id: side
            width: win.slim ? 60 : 232; height: parent.height
            color: Theme.raised
            Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }

            Field {
                id: search
                visible: !win.slim
                x: 10; y: 12; width: parent.width - 20
                icon: "magnifying-glass"; hint: "Search settings"
                onAccepted: { const hit = Prefs.matching(text).find(p => typeof p !== "string"); if (hit) { Prefs.go(hit[0]); text = ""; } }
            }
            ListView {
                id: tabs
                x: 10; y: win.slim ? 12 : 58; width: parent.width - 20; height: parent.height - y - 10
                clip: true; interactive: false
                WheelScroll { view: tabs }
                model: Prefs.matching(win.slim ? "" : search.text)
                delegate: Item {
                    id: tab
                    required property var modelData
                    required property int index
                    readonly property bool heading: typeof modelData === "string"
                    readonly property bool on: !heading && Prefs.page === modelData[0]
                    width: tabs.width; height: heading ? (win.slim ? (index ? 13 : 0) : 32) : 38
                    T { visible: tab.heading && !win.slim; x: 10; y: 8; height: 22; text: tab.heading ? tab.modelData : ""; font.pixelSize: 11; font.weight: Font.Medium; color: Theme.muted }
                    Rule { visible: tab.heading && win.slim && tab.index > 0; y: 6; width: parent.width }
                    Pill { visible: !tab.heading; anchors.fill: parent; anchors.bottomMargin: 2; on: tab.on; hot: tm.containsMouse }
                    Icon { visible: !tab.heading; x: 11; y: 9; size: 18; name: tab.heading ? "" : tab.modelData[2]; color: tab.on ? Theme.accentFg : Theme.fg }
                    T { visible: !tab.heading && !win.slim; x: 40; height: 36; text: tab.heading ? "" : tab.modelData[1]; font.weight: tab.on ? Font.Medium : Font.Normal
                        color: tab.on ? Theme.accentFg : Theme.fg }
                    MouseArea { id: tm; enabled: !tab.heading; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Prefs.go(tab.modelData[0]) }
                }
            }
            T { visible: tabs.count === 0; x: 20; y: 66; height: 22; text: "No results"; color: Theme.muted }
        }
        Rectangle { x: side.width; width: 1; height: parent.height; color: Theme.line }

        // ---- the page ----
        Loader {
            id: page
            x: side.width + 1; width: parent.width - x; height: parent.height - foot.height
            source: win.files[Prefs.page] + ".qml"
            onLoaded: { fade.restart(); win.refocus(); }
            NumberAnimation { id: fade; target: page; property: "opacity"; from: 0; to: 1; duration: Theme.med; easing.type: Easing.OutCubic }
        }
    }

    // ---- unsaved changes ----
    Item {
        id: foot
        readonly property bool on: Prefs.dirty.length > 0
        x: side.width + 1; width: parent.width - x; height: on ? 56 : 0; anchors.bottom: parent.bottom
        clip: true
        Behavior on height { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        Rectangle { width: parent.width; height: 56; color: Theme.raised }
        Rule { width: parent.width }
        T { x: 28; height: 56; width: parent.width - 56 - choice.width; elide: Text.ElideRight; text: "Unsaved changes" + (win.slim ? "" : " in " + Prefs.dirty.join(" and ")); color: Theme.muted }
        Row {
            id: choice
            anchors.right: parent.right; anchors.rightMargin: 28; y: 12; spacing: 8
            Btn { h: 32; text: "Discard"; onClicked: { Prefs.discard(); win.refocus(); } }
            Btn { h: 32; text: "Save"; icon: "floppy-disk"; on: true; onClicked: { Prefs.save(); win.refocus(); } }
        }
    }

    PopupLayer { anchors.fill: parent; onClosed: win.refocus() }
}
