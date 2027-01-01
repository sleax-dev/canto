import QtQuick

// Sideways shelf with eased scrolling
// A plain clipped Item rather than a nested Flickable, so the page keeps the vertical wheel
Item {
    id: shelf
    default property alias contentData: rowHost.data
    property real shelfHeight: 244
    property real spacing: 20
    property real scrollStep: Math.max(200, width * 0.8)

    property bool open: true // false while it is far below the screen
    property real reach: 0 // how far its places are filled
    readonly property real wanted: Math.max(scrollX, targetX) + width * 1.5
    onWantedChanged: reach = Math.max(reach, wanted)

    property real scrollX: 0
    property real targetX: 0
    property bool smoothActive: false

    implicitHeight: shelfHeight
    height: shelfHeight

    readonly property real maxScrollX: Math.max(0, rowHost.implicitWidth + 40 - width)
    property bool canScrollLeft: scrollX > 4
    property bool canScrollRight: maxScrollX > 4 && scrollX < (maxScrollX - 4)
    property bool shelfHovered: hoverWatch.hovered || leftBtn.containsMouse || rightBtn.containsMouse

    onMaxScrollXChanged: {
        if (targetX > maxScrollX) targetX = maxScrollX
        if (scrollX > maxScrollX) scrollX = maxScrollX
    }

    function scrollBy(dx) {
        if (!smoothActive) targetX = scrollX
        targetX = Math.max(0, Math.min(maxScrollX, targetX + dx))
        smoothActive = true
    }

    HoverHandler { id: hoverWatch }

    FrameAnimation {
        running: shelf.smoothActive && shelf.visible
        onTriggered: {
            var clamped = Math.max(0, Math.min(shelf.maxScrollX, shelf.targetX))
            var diff = clamped - shelf.scrollX
            if (Math.abs(diff) < 0.35) {
                shelf.scrollX = clamped
                shelf.smoothActive = false
            } else {
                shelf.scrollX += Theme.glideStep(diff, frameTime)
            }
        }
    }

    // Sideways swipes only; the page keeps the vertical wheel
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        orientation: Qt.Horizontal
        onWheel: function(ev) {
            if (Math.abs(ev.angleDelta.x) > 0) {
                // Same rule as SmoothScroll: whole notches come from a mouse, the rest from a touchpad
                shelf.scrollBy(-(ev.angleDelta.x % 120 === 0 ? ev.angleDelta.x / 120 * Theme.scrollNotch
                              : ev.pixelDelta.x !== 0 ? ev.pixelDelta.x * Theme.scrollTouchpad : ev.angleDelta.x * 1.4))
                ev.accepted = true
            } else {
                ev.accepted = false
            }
        }
    }

    // Plain clipped viewport (no nested Flickable!)
    Item {
        anchors.fill: parent
        clip: true

        Row {
            id: rowHost
            x: -shelf.scrollX
            spacing: shelf.spacing
        }
    }

    component Arrow: IconButton {
        property bool shown: false
        visible: opacity > 0.01
        opacity: shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        anchors.verticalCenter: parent.verticalCenter
        width: 34; height: 34
        iconSize: 16
        iconColor: Theme.textPrimary
        fill: Theme.page ? Theme.alpha(Theme.pageSide, 0.94) : Theme.dark ? Qt.rgba(0.20, 0.20, 0.22, 0.94) : Qt.rgba(1, 1, 1, 0.95)
        hoverFill: Theme.page ? Theme.popupHover : Theme.dark ? "#4A4A4E" : "#FFFFFF"
        border.width: 1
        border.color: Theme.hairlineStrong
    }
    Arrow { id: leftBtn; anchors.left: parent.left; anchors.leftMargin: 8; icon: "chevron-left"; label: qsTr("Scroll back"); shown: shelf.shelfHovered && shelf.canScrollLeft; onClicked: shelf.scrollBy(-shelf.scrollStep) }
    Arrow { id: rightBtn; anchors.right: parent.right; anchors.rightMargin: 14; icon: "chevron-right"; label: qsTr("Scroll forward"); shown: shelf.shelfHovered && shelf.canScrollRight; onClicked: shelf.scrollBy(shelf.scrollStep) }
}
