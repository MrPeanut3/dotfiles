pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// The notification daemon. Popups show for a while (critical ones until dismissed);
// everything stays in the history in the clock and notification menus until cleared.
Singleton {
    id: root
    property var list: []       // newest first: { n, time, popup }
    readonly property int count: list.length
    readonly property var popups: list.filter(e => e.popup)

    function remove(e) { root.list = root.list.filter(x => x !== e); }
    function hide(e) { e.popup = false; root.list = root.list.slice(); }
    function dismiss(e) { if (e.n) e.n.dismiss(); root.remove(e); }
    function clear() { for (const e of root.list.slice()) if (e.n) e.n.dismiss(); root.list = []; }
    function invoke(e, action) { action.invoke(); root.hide(e); }

    function age(t) {
        const m = Math.floor((Clock.date - t) / 60000);
        if (m < 1) return "now";
        if (m < 60) return m + " min ago";
        return Qt.formatTime(t, "HH:mm");
    }

    NotificationServer {
        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: false
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true;
            const e = { n, time: new Date(), popup: !Shell.dnd || n.urgency === NotificationUrgency.Critical };
            n.closed.connect(() => root.remove(e));
            root.list = [e].concat(root.list);
            if (e.popup && n.urgency !== NotificationUrgency.Critical) {
                const ms = n.expireTimeout > 0 ? n.expireTimeout : Config.now("notify").secs * 1000;
                const t = Qt.createQmlObject('import QtQuick; Timer { running: true }', root);
                t.interval = ms;
                t.triggered.connect(() => { root.hide(e); t.destroy(); });
            }
        }
    }
}
