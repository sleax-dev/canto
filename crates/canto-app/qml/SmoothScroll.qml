import QtQuick

// The one scrolling feel of the app. Put it inside any Flickable or ListView:
//     SmoothScroll { flick: theList }
// Speed and glide come from Theme (scrollNotch, scrollTouchpad, scrollGlide).
Item {
    id: root
    property Flickable flick: null
    property bool bar: true

    property real target: 0
    property bool gliding: false
    signal wheeled()
    property bool inPage: false
    property real ownMargin: 0
    Component.onCompleted: {
        for (var p = flick ? flick.parent : null; p; p = p.parent) if (p.objectName === "pages") inPage = true
        if (!inPage) return
        ownMargin = flick.bottomMargin
        flick.bottomMargin = Qt.binding(function() { return root.ownMargin + Theme.bottomInset })
    }

    // A list whose data is refreshed starts again at the top; stay put as long as it shows the same thing
    property bool keepPlace: true
    property var place: null // what the list shows; a new value means a new list
    property var keptPlace: null
    property real keptY: 0
    function remember() { if (flick) { keptY = flick.contentY; keptPlace = place } }
    Connections {
        target: root.flick
        ignoreUnknownSignals: true
        function onContentYChanged() { Qt.callLater(root.remember) }
        function onModelChanged() {
            if (!root.keepPlace || root.keptPlace !== root.place || root.keptY <= root.minY) return
            root.flick.forceLayout()
            root.flick.contentY = root.clamp(root.keptY)
        }
    }

    readonly property real minY: flick ? flick.originY - flick.topMargin : 0
    readonly property real maxY: flick ? Math.max(minY, flick.originY + flick.contentHeight + flick.bottomMargin - flick.height) : 0

    parent: flick
    anchors.fill: parent
    z: 50

    function clamp(y) { return Math.max(minY, Math.min(maxY, y)) }
    function to(y) { target = clamp(y); gliding = true }
    function stop() { gliding = false }

    onMaxYChanged: {
        if (!flick || flick.moving) return
        if (target > maxY) target = maxY
        if (flick.contentY > maxY) flick.contentY = maxY
    }
    Connections {
        target: root.flick
        function onMovementStarted() { root.stop() }
    }

    FrameAnimation {
        running: root.gliding && root.visible
        onTriggered: {
            var goal = root.clamp(root.target), diff = goal - root.flick.contentY
            if (Math.abs(diff) < 0.35) {
                root.flick.contentY = goal
                root.gliding = false
            } else {
                root.flick.contentY += Theme.glideStep(diff, frameTime)
            }
        }
    }

    WheelHandler {
        parent: root.flick
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        orientation: Qt.Vertical
        onWheel: function(ev) {
            // A mouse notch is a multiple of 120. Wayland also sends a tiny pixelDelta for it, which
            // made wheel scrolling crawl; only touchpads use that.
            var a = ev.angleDelta.y
            var delta = a !== 0 && a % 120 === 0 ? a / 120 * Theme.scrollNotch
                      : ev.pixelDelta.y !== 0 ? ev.pixelDelta.y * Theme.scrollTouchpad : a * 1.4
            if (delta === 0 || (ev.modifiers & Qt.ShiftModifier)) { ev.accepted = false; return }
            root.to((root.gliding ? root.target : root.flick.contentY) - delta)
            root.wheeled()
            ev.accepted = true
        }
    }

    Rectangle {
        readonly property real range: root.maxY - root.minY
        visible: root.bar && range > 10
        anchors { right: parent.right; rightMargin: 4 }
        width: 6
        height: Math.max(36, root.height * root.height / Math.max(1, range + root.height))
        y: 4 + (root.flick ? (root.flick.contentY - root.minY) / Math.max(1, range) : 0) * Math.max(0, root.height - 8 - height)
        radius: 3
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(0, 0, 0, 0.24)
        opacity: root.gliding || (root.flick && root.flick.moving) ? 0.85 : 0
        Behavior on opacity { NumberAnimation { duration: 240 } }
    }
}
