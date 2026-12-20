import QtQuick
import qs

Page {
    title: "Lock & power"
    hint: "What happens when you walk away"
    readonly property var mins: [[0, "Never"], [5, "After 5 min"], [10, "After 10 min"], [15, "After 15 min"], [30, "After 30 min"], [60, "After 1 hour"]]
    Group {
        title: "When nobody is using the PC"
        Line { title: "Screen saver"; hint: "Waits while a video plays"; Toggle { key: "saver"; start: Effects.saverOn } }
        Line { title: "Screen saver starts after"; off: !Prefs.get("saver", Effects.saverOn); Amount { key: "saverMins"; start: Math.round(Effects.saverMins); from: 1; to: 30; step: 1; say: v => v + " min" } }
        Line { title: "Lock"; Choice { key: "lockAfter"; start: 0; options: mins } }
        Line { title: "Turn the screens off"; Choice { key: "darkAfter"; start: 0; options: mins } }
        Line { title: "Sleep"; Choice { key: "sleepAfter"; start: 0; options: mins } }
    }
    Group {
        title: "Lock screen"
        Line { title: "Lock before sleep"; Toggle { key: "lockSleep"; start: true } }
    }
}
