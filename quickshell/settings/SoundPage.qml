import QtQuick
import qs

// The volume menu's own sliders and devices: these already change the sound.
Page {
    title: "Sound"
    hint: "What plays and what listens"
    live: true
    Group { VolumeMenu { width: parent.width } }
}
