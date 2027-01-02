import QtQuick

// Thin progress / volume line that thickens under the pointer. Commits while dragging when `live`.
Item {
    id: root
    property real value: 0
    property color track: Theme.dark ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(0, 0, 0, 0.14)
    property color fill: Theme.textPrimary
    property real thickness: 4
    property bool live: true
    // Invisible room around the thin line that still grabs it
    property real grab: 9
    property string label: ""
    readonly property bool dragging: area.pressed
    readonly property bool hovered: area.containsMouse || area.pressed
    property real dragValue: 0
    readonly property real shown: dragging ? dragValue : Math.max(0, Math.min(1, value))
    signal moved(real v)

    implicitHeight: 16
    Accessible.role: Accessible.Slider
    Accessible.name: label
    Accessible.onIncreaseAction: moved(Math.min(1, value + 0.05))
    Accessible.onDecreaseAction: moved(Math.max(0, value - 0.05))

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.hovered ? root.thickness + 3 : root.thickness
        radius: height / 2
        color: root.track
        Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Rectangle {
            width: Math.max(root.shown > 0 ? height : 0, parent.width * root.shown)
            height: parent.height
            radius: height / 2
            color: root.fill
        }
        Rectangle {
            visible: root.hovered
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(parent.width - width, parent.width * root.shown - width / 2))
            width: root.thickness + 9; height: width; radius: width / 2
            color: "#FFFFFF"
            border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.18)
        }
    }
    MouseArea {
        id: area
        anchors { fill: parent; topMargin: -root.grab; bottomMargin: -root.grab; leftMargin: -8; rightMargin: -8 }
        preventStealing: true
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        function at(x) { root.dragValue = Math.max(0, Math.min(1, (x - 8) / root.width)); if (root.live) root.moved(root.dragValue) }
        onPressed: function(m) { at(m.x) }
        onPositionChanged: function(m) { if (pressed) at(m.x) }
        onReleased: if (!root.live) root.moved(root.dragValue)
    }
}
