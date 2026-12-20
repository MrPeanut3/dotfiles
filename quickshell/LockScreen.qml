import QtQuick
import Quickshell
import Quickshell.Wayland

// The lock screen: the wallpaper, softly dimmed, a big clock and date, and one password field.
// Everything rises and fades in when it locks. A wrong password shakes the field and says so under it.
WlSessionLock {
    id: lock
    locked: Lock.locked

    WlSessionLockSurface {
        id: surf
        color: Theme.bg

        Image {
            anchors.fill: parent
            source: Wallpapers.of(surf.screen ? surf.screen.name : "") ? "file://" + Wallpapers.of(surf.screen.name) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(surf.width, surf.height)
        }
        Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.62) }

        Item {
            anchors.fill: parent
            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) Lock.submit();
                else if (e.key === Qt.Key_Escape) Lock.password = "";
                else if (e.key === Qt.Key_Backspace) Lock.password = Lock.password.slice(0, -1);
                else if (e.text && e.text.length === 1 && e.text.charCodeAt(0) >= 32) { Lock.password += e.text; Lock.error = ""; }
                e.accepted = true;
            }

            // notifications, if they may be seen here (Settings > Notifications)
            Column {
                visible: Config.now("notify").locked
                anchors.horizontalCenter: parent.horizontalCenter; y: Theme.top; spacing: Theme.gap
                Repeater {
                    model: ScriptModel { values: Notifs.popups.slice(0, 3) }
                    Panel { id: note; required property var modelData; width: 400; height: card.implicitHeight + edge; enabled: false; NotifCard { id: card; entry: note.modelData; width: parent.width } }
                }
            }

            Column {
                id: col
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -40 + (1 - col.opacity) * 30
                spacing: 0
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatTime(Clock.date, "HH:mm"); font.pixelSize: Math.min(180, surf.width / 7); font.weight: Font.Medium }
                T { anchors.horizontalCenter: parent.horizontalCenter; height: 36; text: Qt.formatDate(Clock.date, "dddd, d MMMM"); font.pixelSize: 18; color: Qt.tint(Theme.fg, Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.4)) }
                Item { width: 1; height: 56 }
                PasswordField {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(360, surf.width - 40)
                    length: Lock.password.length
                    error: Lock.error
                    busy: Lock.busy
                    hint: "Password for " + Quickshell.env("USER")
                }
            }
        }
    }
}
