import QtQuick
import qs

Page {
    id: page
    title: "Notifications"
    hint: "Alerts and do not disturb"
    error: Config.error
    readonly property var n: Config.next("notify")
    function put(values) { Config.set("notify", values); }
    Group {
        Line { icon: "bell-slash"; title: "Do not disturb"; strong: true; hint: "Silences alerts. Notifications are still saved to the history"; Toggle { on: page.n.dnd; onToggled: page.put({ dnd: !on }) } }
    }
    Group {
        title: "Alerts"
        Line { title: "Duration"; hint: "Unless the application sets its own"; Amount { value: page.n.secs; from: 2; to: 20; step: 1; say: v => v + " s"; onMoved: v => page.put({ secs: v }) } }
        Line { title: "Position"; Choice { start: page.n.where; options: [["left", "Top left"], ["middle", "Top centre"], ["right", "Top right"]]; onPicked: v => page.put({ where: v }) } }
        Line { title: "Show on lock screen"; hint: "Visible to anyone near the computer"; Toggle { on: page.n.locked; onToggled: page.put({ locked: !on }) } }
    }
}
