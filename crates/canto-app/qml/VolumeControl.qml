import QtQuick

// Speaker and line: a click is silence and back, dragging or scrolling sets the level
Item {
    id: root
    property real volume: 0
    property real length: 90
    property bool tucked: false // little room: the line comes out under the pointer
    property bool hintAbove: false
    property color iconColor: Theme.textSecondary
    property color fill: Theme.textSecondary
    property alias track: line.track
    property alias thickness: line.thickness
    property alias buttonHeight: speaker.height
    signal changed(real v)
    signal muteToggled()

    implicitWidth: line.x + line.width
    implicitHeight: 32

    HoverHandler { id: over }
    // Up is louder, whichever way pages scroll. A wheel moves in steps, a touchpad in many small
    // ones: both count by their distance
    property real rest: 0
    function scroll(ev) {
        rest += (ev.inverted ? -1 : 1) * ev.angleDelta.y / 120 * 0.05
        var step = Math.trunc(Math.round(rest * 1000) / 10) / 100
        if (step === 0) return
        rest -= step
        changed(Math.max(0, Math.min(1, volume + step)))
    }
    WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: function(ev) { root.scroll(ev) } }

    IconButton {
        id: speaker
        anchors.verticalCenter: parent.verticalCenter
        iconSize: 17
        iconColor: root.iconColor
        icon: root.volume <= 0 ? "volume-mute" : root.volume < 0.5 ? "volume-low" : "volume"
        label: root.volume > 0 ? qsTr("Mute") : qsTr("Unmute")
        onClicked: root.muteToggled()
    }
    Scrubber {
        id: line
        readonly property bool out: !root.tucked || over.hovered || dragging
        anchors.verticalCenter: parent.verticalCenter
        x: speaker.width + (out ? 2 : 0)
        width: out ? root.length : 0
        height: 22
        visible: width > 1
        clip: width < root.length
        Behavior on width { enabled: root.tucked; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        label: qsTr("Volume")
        value: root.volume
        fill: root.fill
        onMoved: function(v) { root.changed(v) }
    }

    // The level in numbers while it changes
    property bool ready: false
    Component.onCompleted: ready = true
    onVolumeChanged: if (ready) linger.restart()
    Timer { id: linger; interval: 900 }
    Rectangle {
        readonly property bool shown: line.dragging || linger.running
        x: line.x + line.width * line.shown - width / 2
        y: root.hintAbove ? -height - 6 : root.height + 6
        width: number.implicitWidth + 16; height: 22; radius: 11
        color: Qt.rgba(0, 0, 0, 0.72)
        opacity: shown ? 1 : 0
        visible: opacity > 0.01 && line.visible
        Behavior on opacity { NumberAnimation { duration: 140 } }
        Text { id: number; anchors.centerIn: parent; text: Math.round(line.shown * 100); font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }); color: "#FFFFFF" }
    }
}
