import QtQuick
import qs

Page {
    title: "Lock & power"
    hint: "Screen saver, screen lock and sleep"
    readonly property var mins: [[0, "Never"], [5, "After 5 minutes"], [10, "After 10 minutes"], [15, "After 15 minutes"], [30, "After 30 minutes"], [60, "After 1 hour"]]
    Group {
        title: "Idle"
        Line { title: "Screen saver"; hint: "Paused during media playback"; Toggle { key: "saver"; start: Effects.saverOn } }
        Line { title: "Screen saver delay"; off: !Prefs.get("saver", Effects.saverOn); Amount { key: "saverMins"; start: Math.round(Effects.saverMins); from: 1; to: 30; step: 1; say: v => v + " min" } }
        Line { title: "Lock screen"; Choice { key: "lockAfter"; start: 0; options: mins } }
        Line { title: "Turn off displays"; Choice { key: "darkAfter"; start: 0; options: mins } }
        Line { title: "Sleep"; Choice { key: "sleepAfter"; start: 0; options: mins } }
    }
    Group {
        title: "Security"
        Line { title: "Require password after sleep"; Toggle { key: "lockSleep"; start: true } }
    }
}
