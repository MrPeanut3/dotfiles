import QtQuick
import QtQuick.Shapes
import qs

// One key of the keyboard seen from above and a little from the front: a top face and the four sloping sides round it, each in its own
// shade. Pressed, it sinks: less side shows in front and the face moves down.
Item {
    id: k
    property color base: "grey"
    property color ink: "white"
    property string legend: ""
    property string upper: ""           // what Shift gives, above the legend
    property bool down: false
    property bool tall: false           // the top row stands on a step: more of its back shows
    readonly property real u: Math.min(width, tall ? height / 1.2 : height)
    readonly property bool small: u < 36
    property real sink: down ? 1 : 0
    Behavior on sink { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
    Behavior on base { ColorAnimation { duration: Theme.fast } }
    // the top face
    readonly property real fl: Math.round(u * 0.11)
    readonly property real ft: Math.round(height * (tall ? 0.34 : 0.05) + u * 0.07 * sink)
    readonly property real fb: Math.round(height - u * (0.2 - 0.13 * sink))
    readonly property real fr: width - fl
    function shade(by) { return by > 0 ? Qt.tint(base, Qt.rgba(1, 1, 1, by)) : Qt.tint(base, Qt.rgba(0, 0, 0, -by)); }

    property real notch: 0              // the lower half starts this much further right (ISO Enter)
    readonly property real half: Math.round(height / 2)
    function at(x, y) { return Qt.point(x, y); }

    component Face: ShapePath { strokeWidth: -1; startX: 0; startY: 0 }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        // back, left (in two steps with a notch), right, front
        Face { fillColor: k.shade(0.1); PathPolyline { path: [k.at(0, 0), k.at(k.width, 0), k.at(k.fr, k.ft), k.at(k.fl, k.ft), k.at(0, 0)] } }
        Face { fillColor: k.shade(-0.2); PathPolyline { path: k.notch
            ? [k.at(0, 0), k.at(k.fl, k.ft), k.at(k.fl, k.half - k.fl), k.at(k.fl + k.notch, k.half - k.fl), k.at(k.fl + k.notch, k.fb), k.at(k.notch, k.height), k.at(k.notch, k.half), k.at(0, k.half), k.at(0, 0)]
            : [k.at(0, 0), k.at(k.fl, k.ft), k.at(k.fl, k.fb), k.at(0, k.height), k.at(0, 0)] } }
        Face { fillColor: k.shade(-0.28); PathPolyline { path: [k.at(k.width, 0), k.at(k.width, k.height), k.at(k.fr, k.fb), k.at(k.fr, k.ft), k.at(k.width, 0)] } }
        Face { fillColor: k.shade(-0.42); PathPolyline { path: [k.at(k.notch, k.height), k.at(k.fl + k.notch, k.fb), k.at(k.fr, k.fb), k.at(k.width, k.height), k.at(k.notch, k.height)] } }
    }
    // the top face, a shallow dish: a touch darker towards the back
    Rectangle {
        x: k.fl + k.notch; y: k.ft; width: k.fr - x; height: k.fb - k.ft
        gradient: Gradient { GradientStop { position: 0; color: k.shade(-0.07) } GradientStop { position: 1; color: k.shade(0.06) } }
    }
    Rectangle { visible: k.notch > 0; x: k.fl; y: k.ft; width: k.notch + 1; height: k.half - k.fl - k.ft; color: k.shade(-0.05) }
    Item {
        x: k.fl; y: k.ft; width: k.fr - k.fl; height: k.fb - k.ft
        T { visible: k.upper !== ""; anchors.horizontalCenter: parent.horizontalCenter; y: 1; height: parent.height / 2; text: k.upper; color: k.ink; opacity: 0.75; font.pixelSize: k.small ? 8 : 10 }
        T { width: parent.width; height: k.upper ? parent.height / 2 : parent.height; y: k.upper ? parent.height / 2 - 2 : 0; horizontalAlignment: Text.AlignHCenter
            text: k.legend; color: k.ink; font.weight: Font.Medium
            fontSizeMode: Text.HorizontalFit; minimumPixelSize: 6; font.pixelSize: k.legend.length > 1 ? (k.small ? 8 : 9) : k.upper ? (k.small ? 9 : 11) : k.small ? 11 : 13 }
    }
}
