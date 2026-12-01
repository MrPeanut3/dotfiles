import QtQuick

// The month: ISO weeks down the left, today as an accent circle. The arrows, Left/Right or the scroll
// wheel change month; the days slide in from the side they came from.
Item {
    id: win
    height: 48 + ch * 7 + 6

    property int offset: 0   // months from now
    readonly property date today: Clock.date
    readonly property date month: new Date(today.getFullYear(), today.getMonth() + offset, 1)
    readonly property date start: { const d = new Date(month); d.setDate(1 - ((d.getDay() + 6) % 7)); return d; }
    readonly property real cw: (width - 40) / 7
    readonly property int ch: 34

    function isoWeek(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        t.setUTCDate(t.getUTCDate() + 4 - (t.getUTCDay() || 7));
        return Math.ceil(((t - new Date(Date.UTC(t.getUTCFullYear(), 0, 1))) / 86400000 + 1) / 7);
    }
    function day(w, i) { const d = new Date(start); d.setDate(start.getDate() + 7 * w + i); return d; }
    function same(a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate(); }
    function step(d) { go(d === 0 ? 0 : offset + d); }
    function go(o) {
        if (o === offset) return;
        slide.from = o > offset ? 28 : -28;
        offset = o;
        slide.restart(); fade.restart();
    }

    MouseArea { anchors.fill: parent; onWheel: w => win.step(w.angleDelta.y > 0 ? -1 : 1) }

    T { x: 10; height: 44; text: Qt.formatDate(win.month, "MMMM yyyy"); font.pixelSize: 15; font.weight: Font.Medium }
    Row {
        anchors.right: parent.right; height: 44; spacing: 2
        Btn { visible: win.offset !== 0; text: "Today"; anchors.verticalCenter: parent.verticalCenter; onClicked: win.go(0) }
        Btn { icon: "caret-left"; anchors.verticalCenter: parent.verticalCenter; onClicked: win.step(-1) }
        Btn { icon: "caret-right"; anchors.verticalCenter: parent.verticalCenter; onClicked: win.step(1) }
    }

    Item {
        id: grid
        y: 48
        width: parent.width; height: win.ch * 7
        NumberAnimation { id: slide; target: grid; property: "x"; to: 0; duration: Theme.med; easing.type: Easing.OutCubic }
        NumberAnimation { id: fade; target: grid; property: "opacity"; from: 0.2; to: 1; duration: Theme.med; easing.type: Easing.OutCubic }
        T { x: 0; width: 40; height: win.ch; horizontalAlignment: Text.AlignHCenter; text: "Wk"; font.pixelSize: 11; color: Theme.muted }
        Repeater {
            model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
            T { required property string modelData; required property int index
                x: 40 + win.cw * index; width: win.cw; height: win.ch; horizontalAlignment: Text.AlignHCenter
                text: modelData; font.pixelSize: 11; color: Theme.muted }
        }
        Repeater {
            model: 6
            Item {
                id: wk
                required property int index
                y: win.ch * (index + 1); width: parent.width; height: win.ch
                T { width: 40; height: win.ch; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 11; color: Theme.muted; opacity: 0.7
                    text: win.isoWeek(win.day(wk.index, 0)) }
                Repeater {
                    model: 7
                    Item {
                        id: dc
                        required property int index
                        readonly property date d: win.day(wk.index, index)
                        readonly property bool today: win.same(d, win.today)
                        x: 40 + win.cw * index; width: win.cw; height: win.ch
                        Rectangle {
                            anchors.centerIn: parent; width: 30; height: 30; radius: 0
                            color: dc.today ? Theme.accent : hov.containsMouse ? Theme.hover : "transparent"
                            Behavior on color { ColorAnimation { duration: Theme.fast } }
                        }
                        T { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; text: dc.d.getDate(); font.weight: dc.today ? Font.DemiBold : Font.Normal
                            color: dc.today ? Theme.accentFg : dc.d.getMonth() === win.month.getMonth() ? Theme.fg : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.6) }
                        MouseArea { id: hov; anchors.fill: parent; hoverEnabled: true }
                    }
                }
            }
        }
    }
}
