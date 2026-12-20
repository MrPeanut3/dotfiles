import QtQuick
import qs

// The volume menu's own sliders and devices. Like there, the sound changes while a slider moves: it has to be heard.
Page {
    title: "Sound"
    hint: "Output and input devices. Volume changes apply immediately"
    Group { VolumeMenu { width: parent.width } }
}
