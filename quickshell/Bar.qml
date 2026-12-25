import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "settings"

// The bar: a rounded island floating Theme.gap below the top edge. Power and Settings at the far left, then the
// focused window (no workspaces: the desktop is endless), the volume OSD in the middle while it shows,
// status cells on the right. The transparent strip around the island lets clicks through (mask).
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    readonly property string name: modelData.name
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "hc-bar"
    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barZone
    exclusiveZone: Theme.barZone
    color: "transparent"
    mask: Region { item: island }
    Component.onCompleted: { const b = Shell.bars; b[name] = bar; Shell.bars = b; }

    Rectangle {
        id: island
        x: Theme.gap; y: Theme.gap
        width: bar.width - 2 * Theme.gap; height: Theme.bar
        radius: Theme.radius
        color: Theme.surface
        border.width: Theme.outlineW; border.color: Theme.outline

        // far left: the power menu
        BarCell {
            id: power
            x: 4
            icon: "power"
            tip: "Power"
            opened: bar.showing("power")
            onClicked: Shell.toggle("power", bar.name)
        }

        // next to it: the Settings window
        BarCell {
            id: gear
            x: power.x + power.width + 2
            icon: "gear"
            tip: "Settings"
            opened: Prefs.open
            onClicked: { Shell.close(); if (Prefs.open) Prefs.close(); else Prefs.open = true; }
        }

        // left: focused window, "class  title"; fades when it changes
        Row {
            id: titleRow
            x: gear.x + gear.width + 10
            height: Theme.bar
            spacing: 8
            width: Math.max(0, cells.x - x - Theme.pad)
            visible: Shell.open !== "screenshot" || Shell.screenName !== bar.name
            readonly property bool focused: { const t = ToplevelManager.activeToplevel; return !!t && t.activated; }
            readonly property string cls: {
                if (Shell.open === "overview" && Shell.screenName === bar.name) return "";
                const t = ToplevelManager.activeToplevel; return t && t.activated ? (t.appId || "") : "";
            }
            readonly property string text: {
                if (Shell.open === "overview" && Shell.screenName === bar.name) return "Overview";
                const t = ToplevelManager.activeToplevel;
                if (!t || !t.activated) return "Desktop";
                return t.title || t.appId || "";
            }
            onTextChanged: { titleFade.restart(); }
            NumberAnimation { id: titleFade; target: titleRow; property: "opacity"; from: 0.35; to: 1; duration: Theme.med; easing.type: Easing.OutCubic }

            Icon { anchors.verticalCenter: parent.verticalCenter; name: titleRow.focused ? "app-window" : "squares-four"; color: Theme.muted; size: 16 }
            T {
                id: cls
                visible: titleRow.cls !== "" && titleRow.cls !== titleRow.text
                height: Theme.bar; text: titleRow.cls; font.weight: Font.Medium
            }
            T {
                height: Theme.bar
                width: Math.max(0, titleRow.width - 24 - (cls.visible ? cls.width + 8 : 0))
                elide: Text.ElideRight
                text: titleRow.text
                color: cls.visible ? Theme.muted : Theme.fg
            }
        }

        // centre: the volume OSD for 1.5 s after a change
        Osd { anchors.centerIn: parent; active: Shell.focusedScreen === bar.name; screenName: bar.name }
        ScreenshotBar { visible: Shell.open === "screenshot" && Shell.screenName === bar.name; anchors.horizontalCenter: parent.horizontalCenter }

        // a click on the bar's empty part closes whatever menu is open
        MouseArea { anchors { left: gear.right; top: parent.top; bottom: parent.bottom; right: cells.left } z: -1; onClicked: Shell.close() }

        // right: status cells; from the right: clock, system, notifications, volume, brightness, tray, zoom
        Row {
            id: cells
            anchors.right: parent.right; anchors.rightMargin: 4
            height: Theme.bar
            spacing: 2

            // only while recording: how long, click to stop
            BarCell {
                visible: Record.active
                icon: "record"
                value: Record.length
                opened: true
                onClicked: Record.stop()
            }
            // only while this monitor is zoomed: how far, click for normal size. Leftmost but for the recording,
            // so the other cells stay put when it comes and goes
            BarCell {
                readonly property real zoom: Pan.of(bar.name).zoom
                opacity: zoom !== 1 ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                icon: "magnifying-glass"
                value: Math.round(zoom * 100) + "%"
                strong: true
                tip: "Zoom · click to reset"
                onClicked: Desk.run(["zoom", "reset"])
                onScrolled: d => Desk.run(["zoom", d > 0 ? "in" : "out"])
            }
            Row {
                visible: SystemTray.items.values.length > 0
                height: Theme.bar
                spacing: 0
                rightPadding: 6
                Repeater {
                    model: SystemTray.items
                    TrayIcon { required property var modelData; item: modelData; screenName: bar.name }
                }
            }
            // only where a screen can change brightness (DDC/CI monitor, laptop backlight): this monitor's level
            BarCell {
                visible: Brightness.available
                readonly property int level: Brightness.percentOn(bar.name)
                icon: level < 50 ? "sun-dim" : "sun"
                value: level + "%"
                tip: "Brightness · scroll to change"
                opened: bar.showing("brightness")
                onClicked: Shell.toggle("brightness", bar.name)
                onScrolled: d => Brightness.nudge(d > 0 ? 5 : -5)
            }
            BarCell {
                icon: Audio.muted ? "speaker-x" : Audio.percent < 34 ? "speaker-none" : Audio.percent < 67 ? "speaker-low" : "speaker-high"
                value: Audio.muted ? "Muted" : Audio.percent + "%"
                tip: "Sound · scroll to change"
                opened: bar.showing("volume")
                onClicked: Shell.toggle("volume", bar.name)
                onScrolled: d => Audio.nudge(d > 0 ? 5 : -5)
            }
            BarCell {
                icon: Shell.dnd ? "bell-slash" : Notifs.count > 0 ? "bell-ringing" : "bell"
                value: Notifs.count > 0 ? Notifs.count : ""
                badge: Notifs.count > 0 && !Shell.dnd
                tip: Shell.dnd ? "Do not disturb is on" : Notifs.count ? Notifs.count + " notifications" : "No notifications"
                opened: bar.showing("notifications")
                onClicked: Shell.toggle("notifications", bar.name)
            }
            BarCell {
                icon: Stats.icon(Stats.key); value: Stats.value(Stats.key)
                tip: Stats.name(Stats.key) + " · double-click for the next one"
                opened: bar.showing("system")
                doubles: true
                onClicked: Shell.toggle("system", bar.name)
                onDoubleClicked: Stats.next()
            }
            BarCell {
                property bool date: false
                icon: date ? "calendar-blank" : "clock"
                value: date ? Qt.formatDate(Clock.date, "ddd d MMM") : Qt.formatTime(Clock.date, "HH:mm")
                strong: true
                tip: Qt.formatDate(Clock.date, "dddd d MMMM yyyy") + " · double-click to switch"
                opened: bar.showing("clock")
                doubles: true
                onClicked: Shell.toggle("clock", bar.name)
                onDoubleClicked: date = !date
            }
        }
    }

    function showing(what) { return Shell.open === what && Shell.screenName === bar.name; }
}
