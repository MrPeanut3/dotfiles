import QtQuick
import qs

Page {
    id: page
    title: "Lock & power"
    hint: "Screen saver, screen lock and sleep"
    error: Config.error
    readonly property var i: Config.next("idle")
    readonly property bool saver: Config.wanted("saver", Effects.saverOn)
    readonly property int saverMins: Config.wanted("saverMins", Math.max(1, Math.round(Effects.saverMins)))
    function put(values) { Config.set("idle", values); }
    readonly property var mins: [[0, "Never"], [5, "After 5 minutes"], [10, "After 10 minutes"], [15, "After 15 minutes"], [30, "After 30 minutes"], [60, "After 1 hour"]]
    Group {
        title: "Idle"
        Line { title: "Screen saver"; hint: "Paused during media playback, like everything here"; Toggle { on: page.saver; onToggled: Config.want("power", "saver", !on, Effects.saverOn) } }
        Line { title: "Screen saver delay"; off: !page.saver; Amount { value: page.saverMins; from: 1; to: 30; step: 1; say: v => v + " min"; onMoved: v => Config.want("power", "saverMins", v, Math.max(1, Math.round(Effects.saverMins))) } }
        Line { title: "Lock screen"; Choice { start: page.i.lock; options: page.mins; onPicked: v => page.put({ lock: v }) } }
        Line { title: "Turn off displays"; Choice { start: page.i.dark; options: page.mins; onPicked: v => page.put({ dark: v }) } }
        Line { title: "Sleep"; hint: "Programs stop while the computer sleeps"; Choice { start: page.i.sleep; options: page.mins; onPicked: v => page.put({ sleep: v }) } }
    }
    Group {
        title: "Security"
        Line { title: "Require password after sleep"; Toggle { on: page.i.lockSleep; onToggled: page.put({ lockSleep: !on }) } }
    }
}
