import QtQuick
import qs

Page {
    title: "Notifications"
    hint: "What pops up, and for how long"
    Group {
        Line { icon: "bell-slash"; title: "Do not disturb"; strong: true; hint: "Nothing pops up; everything still goes to the list"; Toggle { key: "dnd"; start: Shell.dnd } }
    }
    Group {
        title: "Popups"
        Line { title: "Show for"; Amount { key: "popupSecs"; start: 5; from: 2; to: 20; step: 1; say: v => v + " s" } }
        Line { title: "Where"; Choice { key: "popupWhere"; start: "right"; options: [["left", "Top left"], ["middle", "Top middle"], ["right", "Top right"]] } }
        Line { title: "Show on the lock screen"; Toggle { key: "popupLocked"; start: false } }
    }
}
