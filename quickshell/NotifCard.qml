import QtQuick
import Quickshell.Services.Notifications

// One notification: app and age on top, summary, body, then its actions as buttons.
// Critical ones get an accent dot by the app name (the popup's border turns accent too).
Item {
    id: card
    property var entry
    readonly property var n: entry ? entry.n : null
    readonly property bool crit: n && n.urgency === NotificationUrgency.Critical
    readonly property var actions: n ? n.actions.filter(a => a.identifier !== "default") : []
    width: 400
    implicitHeight: body.y + body.height + 12 + (actions.length ? 38 : 0)

    Row {
        x: 10; y: 6; height: 22; spacing: 6
        Rectangle { visible: card.crit; width: 7; height: 7; radius: 0; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
        T { height: parent.height; text: card.n ? (card.n.appName || "Notification") : ""; font.pixelSize: 12; font.weight: Font.Medium; color: card.crit ? Theme.fg : Theme.muted }
        T { height: parent.height; text: card.entry ? "· " + Notifs.age(card.entry.time) : ""; font.pixelSize: 12; color: Theme.muted }
    }
    HoverHandler { id: hov }
    Btn { anchors.right: parent.right; y: 2; h: 26; icon: "x"; opacity: hov.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        onClicked: Notifs.dismiss(card.entry) }

    Column {
        id: body
        x: 10; y: 32
        width: parent.width - 20
        spacing: 3
        T { width: parent.width; text: card.n ? card.n.summary : ""; font.pixelSize: 14; font.weight: Font.Medium; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
        T { width: parent.width; visible: text !== ""; text: card.n ? card.n.body : ""; color: Qt.tint(Theme.fg, Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.45))
            wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; lineHeight: 1.15 }
    }
    MouseArea {
        id: area
        x: 0; y: 0; width: parent.width; height: body.y + body.height + 12
        z: -1
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => {
            if (m.button === Qt.RightButton) { Notifs.dismiss(card.entry); return; }
            const def = card.n ? card.n.actions.find(a => a.identifier === "default") : null;
            if (def) Notifs.invoke(card.entry, def); else Notifs.hide(card.entry);
        }
    }

    Row {
        visible: card.actions.length > 0
        x: 6; y: body.y + body.height + 10
        spacing: 6
        Repeater {
            model: card.actions
            Btn {
                required property var modelData
                text: modelData.text || modelData.identifier
                h: 30
                Rectangle { anchors.fill: parent; radius: Theme.radiusSm; color: "transparent"; border.width: 1; border.color: Theme.line; z: -1 }
                onClicked: Notifs.invoke(card.entry, modelData)
            }
        }
    }
}
