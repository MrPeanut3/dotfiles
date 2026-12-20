import QtQuick
import qs

Page {
    title: "Notifications"
    hint: "Alerts and do not disturb"
    Group {
        Line { icon: "bell-slash"; title: "Do not disturb"; strong: true; hint: "Silences alerts. Notifications are still saved to the history"; Toggle { key: "dnd"; start: Shell.dnd } }
    }
    Group {
        title: "Alerts"
        Line { title: "Duration"; Amount { key: "popupSecs"; start: 5; from: 2; to: 20; step: 1; say: v => v + " s" } }
        Line { title: "Position"; Choice { key: "popupWhere"; start: "right"; options: [["left", "Top left"], ["middle", "Top centre"], ["right", "Top right"]] } }
        Line { title: "Show on lock screen"; Toggle { key: "popupLocked"; start: false } }
    }
}
