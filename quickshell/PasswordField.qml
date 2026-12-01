import QtQuick

// A password field: rounded, a lock icon, one dot per typed character (each pops in), a hint while empty.
// `error` shows under it in the accent colour and the field shakes once; `busy` pulses the dots.
Item {
    id: f
    property int length: 0
    property string error: ""
    property bool busy: false
    property string hint: "Password"
    implicitHeight: 48 + 26
    onErrorChanged: if (error) shake.restart()

    Rectangle {
        id: box
        width: parent.width; height: 48
        radius: 0
        color: Theme.raised
        border.width: 1.5
        border.color: f.error ? Theme.accent : Theme.line
        Behavior on border.color { ColorAnimation { duration: Theme.fast } }

        Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: "lock"; size: 18; color: Theme.muted }
        T { x: 48; height: parent.height; text: f.busy ? "Checking…" : f.hint; color: Theme.muted; visible: f.length === 0 }
        Row {
            x: 48; anchors.verticalCenter: parent.verticalCenter; spacing: 6
            Repeater {
                model: Math.min(f.length, 24)
                Rectangle {
                    width: 9; height: 9; radius: 0; color: Theme.fg
                    scale: 0
                    Component.onCompleted: scale = 1
                    Behavior on scale { NumberAnimation { duration: Theme.med; easing.type: Easing.OutBack } }
                    SequentialAnimation on opacity {
                        running: f.busy; loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: 450; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 450; easing.type: Easing.InOutSine }
                    }
                    Connections { target: f; function onBusyChanged() { if (!f.busy) opacity = 1; } }
                }
            }
        }
    }
    T {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 54; height: 18
        text: f.error; color: Theme.accent; font.pixelSize: 12; font.weight: Font.Medium
        opacity: f.error ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }

    SequentialAnimation {
        id: shake
        NumberAnimation { target: box; property: "x"; to: -10; duration: 50 }
        NumberAnimation { target: box; property: "x"; to: 9; duration: 70 }
        NumberAnimation { target: box; property: "x"; to: -6; duration: 70 }
        NumberAnimation { target: box; property: "x"; to: 3; duration: 60 }
        NumberAnimation { target: box; property: "x"; to: 0; duration: 60 }
    }
}
