import QtQuick
import Quickshell
import Quickshell.Wayland

// Notification popups: float under the bar's right end on the focused monitor (or left or middle: Settings > Notifications), newest on
// top, each a card of its own. New ones slide in from that side, gone ones slide out, the rest glide into place.
// Hidden while a menu is open, so the two never overlap.
PanelWindow {
    id: win
    screen: { for (const s of Quickshell.screens) if (s.name === Shell.focusedScreen) return s; return Quickshell.screens[0]; }
    visible: (Notifs.popups.length > 0 || linger.running) && !Shell.menu
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hc-notifications"
    exclusionMode: ExclusionMode.Ignore
    readonly property string where: Config.now("notify").where
    readonly property int from: where === "left" ? -1 : where === "right" ? 1 : 0
    anchors { top: true; right: win.where === "right"; left: win.where === "left" }
    margins.top: Theme.top
    margins.right: Theme.gap
    margins.left: Theme.gap
    implicitWidth: 400
    implicitHeight: Math.max(1, list.contentHeight)
    color: "transparent"

    // keep the window a moment after the last popup goes, so its slide-out can play
    readonly property int shown: Notifs.popups.length
    onShownChanged: if (shown === 0) linger.restart()
    Timer { id: linger; interval: Theme.med + 60 }

    ListView {
        id: list
        anchors.fill: parent
        interactive: false
        spacing: Theme.gap
        model: ScriptModel { values: Notifs.popups.slice(0, 4) }
        delegate: Panel {
            id: d
            required property var modelData
            width: 400
            height: card.implicitHeight + edge
            ruleColor: card.crit ? Theme.accent : Theme.line
            NotifCard { id: card; entry: d.modelData; width: parent.width }
        }
        add: Transition {
            NumberAnimation { property: "x"; from: 60 * win.from; to: 0; duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.med }
        }
        remove: Transition {
            NumberAnimation { property: "x"; to: 80 * win.from; duration: Theme.med; easing.type: Easing.InCubic }
            NumberAnimation { property: "opacity"; to: 0; duration: Theme.med }
        }
        displaced: Transition { NumberAnimation { property: "y"; duration: Theme.med; easing.type: Easing.OutCubic } }
    }
}
