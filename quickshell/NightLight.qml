pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Night light through hyprsunset, set in Settings > Display or turned on by its tile in the menu (Config, "night").
// On the schedule it shines from sunset to sunrise, worked out from the time zone's place (nothing is looked up online).
Singleton {
    id: root
    readonly property var set_: Config.now("night")
    readonly property bool wanted: set_.on
    readonly property int kelvin: set_.kelvin
    readonly property bool on: wanted && (set_.when !== "sunset" || dark)
    function toggle() { Config.put("night", { on: !wanted }); }

    // ---- the sun ----
    property var place: null            // [latitude, longitude]
    readonly property var sun: times(Clock.date.getFullYear(), Clock.date.getMonth(), Clock.date.getDate())
    readonly property int minute: Clock.date.getHours() * 60 + Clock.date.getMinutes()
    readonly property bool dark: sun.up === sun.down ? sun.night : minute < sun.up || minute >= sun.down
    readonly property string hours: sun.up === sun.down ? "" : clock(sun.down) + " – " + clock(sun.up)
    function clock(m) { return ("0" + Math.floor(m / 60)).slice(-2) + ":" + ("0" + m % 60).slice(-2); }
    // sunrise and sunset in minutes of the local day (the usual approximation, a few minutes off at most)
    function times(y, mo, d) {
        if (!place) return { up: 7 * 60, down: 19 * 60, night: false };
        const rad = Math.PI / 180, noon = new Date(y, mo, d, 12), n = Math.round((noon - new Date(y, 0, 1, 12)) / 86400000) + 1;
        const g = 2 * Math.PI / 365 * (n - 1);
        const eq = 229.18 * (0.000075 + 0.001868 * Math.cos(g) - 0.032077 * Math.sin(g) - 0.014615 * Math.cos(2 * g) - 0.040849 * Math.sin(2 * g));
        const dec = 0.006918 - 0.399912 * Math.cos(g) + 0.070257 * Math.sin(g) - 0.006758 * Math.cos(2 * g) + 0.000907 * Math.sin(2 * g) - 0.002697 * Math.cos(3 * g) + 0.00148 * Math.sin(3 * g);
        const c = Math.cos(90.833 * rad) / (Math.cos(place[0] * rad) * Math.cos(dec)) - Math.tan(place[0] * rad) * Math.tan(dec);
        if (c > 1 || c < -1) return { up: 0, down: 0, night: c > 1 };       // polar night or day
        const half = Math.acos(c) / rad * 4, mid = 720 - 4 * place[1] - eq - noon.getTimezoneOffset();
        const day = m => (Math.round(m) + 1440) % 1440;
        return { up: day(mid - half), down: day(mid + half), night: false };
    }
    Process {       // "+5005+01426" for Europe/Prague
        running: true
        command: ["sh", "-c", "z=$(readlink -f /etc/localtime); z=${z#*/zoneinfo/}; awk -F '\\t' -v z=\"$z\" '$3 == z { print $2; exit }' /usr/share/zoneinfo/zone.tab"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.trim().match(/^([+-])(\d{2})(\d{2})(\d{2})?([+-])(\d{3})(\d{2})(\d{2})?$/);
                if (m) root.place = [(m[1] === "-" ? -1 : 1) * (Number(m[2]) + m[3] / 60), (m[5] === "-" ? -1 : 1) * (Number(m[6]) + m[7] / 60)];
            }
        }
    }

    // ---- hyprsunset ----
    onOnChanged: run()
    onKelvinChanged: if (on) run()
    property bool again: false
    function run() { if (worker.running) { again = true; return; } worker.command = ["sh", "-c", script, "sh", on ? String(kelvin) : ""]; worker.running = true; }
    // only this desktop's own hyprsunset; a running one takes a new temperature
    readonly property string script: "mine=; for p in $(pgrep -x hyprsunset); do tr '\\0' '\\n' < /proc/$p/environ 2>/dev/null | grep -qxF \"HYPRLAND_INSTANCE_SIGNATURE=$HYPRLAND_INSTANCE_SIGNATURE\" && mine=$p; done; "
        + "if [ -z \"$1\" ]; then [ -z \"$mine\" ] || kill $mine; elif [ -n \"$mine\" ] && hyprctl hyprsunset temperature \"$1\" | grep -qx ok; then :; else [ -z \"$mine\" ] || { kill $mine; sleep 0.2; }; setsid -f hyprsunset -t \"$1\" >/dev/null 2>&1 < /dev/null; fi"
    Process { id: worker; onExited: if (root.again) { root.again = false; Qt.callLater(root.run); } }
}
