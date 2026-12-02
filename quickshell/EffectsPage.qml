import QtQuick

// The picker's Effects page: a switch and a slider for each effect of the ASCII wallpapers, and the screen saver. Everything applies at once.
Column {
    id: page
    spacing: 6

    component EffectRow: Row {
        id: r
        property string title
        property string hint
        property string flag: ""            // Effects key of the switch ("" = no switch)
        property string key                 // Effects key of the slider
        property real from
        property real to
        property real step
        property string shown               // the value as text
        spacing: 16
        height: 40
        Column {
            width: 220; anchors.verticalCenter: parent.verticalCenter
            T { text: r.title; font.pixelSize: 13; font.weight: Font.Medium }
            T { text: r.hint; font.pixelSize: 11; color: Theme.muted }
        }
        Item {
            width: 56; height: 30; anchors.verticalCenter: parent.verticalCenter
            Btn { visible: r.flag !== ""; anchors.centerIn: parent; text: Effects[r.flag] ? "On" : "Off"; on: !!Effects[r.flag]; onClicked: Effects.set(r.flag, !Effects[r.flag]) }
        }
        Slider {
            width: 400; anchors.verticalCenter: parent.verticalCenter
            from: r.from; to: r.to; step: r.step; value: Effects[r.key]
            opacity: r.flag === "" || Effects[r.flag] ? 1 : 0.4
            onMoved: v => Effects.set(r.key, v)
        }
        T { width: 90; height: 40; text: r.shown; font.pixelSize: 12; color: Theme.muted }
    }

    EffectRow { title: "Fractal movement"; hint: "Live fractals flow and breathe"; flag: "motionOn"; key: "motionSpeed"; from: 0.25; to: 3; step: 0.05; shown: Effects.motionSpeed.toFixed(2) + "× speed" }
    EffectRow { title: "Follow the mouse"; hint: "The picture shifts after the pointer"; flag: "mouseOn"; key: "mouseReach"; from: 4; to: 100; step: 1; shown: Math.round(Effects.mouseReach) + " px" }
    EffectRow { title: "Pincushion"; hint: "Lines bow in, corners stretch"; flag: "bendOn"; key: "bend"; from: 0.02; to: 0.3; step: 0.01; shown: Effects.bend.toFixed(2) }
    EffectRow { title: "Vignette"; hint: "The corners fall off into the dark"; flag: "vignetteOn"; key: "vignette"; from: 0.2; to: 1; step: 0.05; shown: Math.round(Effects.vignette * 100) + " %" }
    Rule { width: parent.width }
    EffectRow { title: "Screen saver"; hint: "Starts after this long without input"; flag: "saverOn"; key: "saverMins"; from: 1; to: 30; step: 1; shown: Math.round(Effects.saverMins) + " min" }
    EffectRow { title: "Screen saver zoom"; hint: "How fast it dives into the fractal"; key: "saverSpeed"; from: 0.25; to: 3; step: 0.05; shown: Effects.saverSpeed.toFixed(2) + "× speed" }
    Row {
        spacing: 10
        Btn { text: "Start screen saver now"; onClicked: Saver.start() }
        Btn { text: "Reset to defaults"; onClicked: Effects.reset() }
    }
}
