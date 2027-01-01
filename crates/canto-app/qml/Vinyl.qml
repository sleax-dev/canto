import QtQuick

// The cover as the label of a turning record; the needle moves inwards as the song goes on
Item {
    id: vinyl
    property url cover: ""
    property bool playing: false
    property real progress: 0
    property bool still: false // no turning (reduced motion)
    readonly property real size: width
    height: width

    Item {
        id: disc
        anchors.fill: parent
        property real angle: 0
        rotation: angle
        Timer { interval: 16; repeat: true; running: vinyl.playing && vinyl.visible && !vinyl.still; onTriggered: disc.angle = (disc.angle + 3.2) % 360 } // 33 1/3 turns a minute
        Canvas {
            anchors.fill: parent
            onPaint: {
                var c = getContext("2d"), r = width / 2
                c.reset()
                c.beginPath(); c.arc(r, r, r - 1, 0, 2 * Math.PI); c.fillStyle = "#0E0E10"; c.fill()
                for (var g = r * 0.50; g < r * 0.97; g += Math.max(1.6, r * 0.011)) {
                    c.beginPath(); c.arc(r, r, g, 0, 2 * Math.PI)
                    c.strokeStyle = Qt.rgba(1, 1, 1, Math.round(g / r * 100) % 12 === 0 ? 0.012 : 0.05); c.lineWidth = 0.8; c.stroke()
                }
            }
            onWidthChanged: requestPaint()
        }
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.46; height: width; radius: width / 2; color: "#2A2A2E" }
        RoundedImage { anchors.centerIn: parent; width: Math.round(parent.width * 0.45); height: width; radius: width / 2; source: vinyl.cover }
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.028; height: width; radius: width / 2; color: "#0E0E10"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.25) }
    }
    // The light stays where it is while the record turns under it
    Canvas {
        anchors.fill: parent
        onPaint: {
            var c = getContext("2d"), r = width / 2, sheen = c.createConicalGradient(r, r, 0.6)
            c.reset()
            ;[[0, 0], [0.06, 0.13], [0.12, 0], [0.5, 0], [0.56, 0.10], [0.62, 0], [1, 0]].forEach(function(s) { sheen.addColorStop(s[0], Qt.rgba(1, 1, 1, s[1])) })
            c.beginPath(); c.arc(r, r, r - 1, 0, 2 * Math.PI); c.arc(r, r, r * 0.47, 0, 2 * Math.PI, true); c.fillStyle = sheen; c.fill()
        }
        onWidthChanged: requestPaint()
    }
    // Arm: turns around its base so that the needle runs from the outer groove to the label
    Item {
        id: arm
        x: vinyl.size; y: vinyl.size * 0.10
        width: 0; height: vinyl.size * 0.56
        transformOrigin: Item.Top
        // In small steps, and only when seen: an animation that never ends keeps the whole window drawing
        readonly property real place: vinyl.visible ? Math.round(Math.max(0, Math.min(1, vinyl.progress)) * 300) / 300 : 0
        rotation: vinyl.playing || place > 0 ? 6.9 + 20.6 * place : -8
        Behavior on rotation { enabled: vinyl.visible; NumberAnimation { duration: 650; easing.type: Easing.InOutCubic } }
        Rectangle { x: -width / 2; y: -width / 2; width: vinyl.size * 0.085; height: width; radius: width / 2; color: "#3A3A3E"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.18) }
        Rectangle { x: -width / 2; width: Math.max(3, vinyl.size * 0.012); height: parent.height; radius: width / 2; color: "#D2D2D6" }
        Rectangle { x: -width / 2; y: parent.height - height * 0.7; width: vinyl.size * 0.034; height: vinyl.size * 0.075; radius: 3; color: "#E8E8EC" }
        Rectangle { x: -width / 2; y: -width / 2; width: vinyl.size * 0.035; height: width; radius: width / 2; color: "#E8E8EC" }
    }
}
