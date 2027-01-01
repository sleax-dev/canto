import QtQuick

// The grip at the end of a row that can be moved
Item {
    id: handle
    property DragSort sorter: null
    property Item row: null // the delegate this handle belongs to
    property int index: 0
    property int low: 0
    property int high: 0
    property color color: Theme.textTertiary
    readonly property bool containsMouse: area.containsMouse || area.pressed
    implicitWidth: 24; implicitHeight: 28
    Accessible.role: Accessible.Grip
    Accessible.name: qsTr("Drag to move")
    SfIcon { anchors.centerIn: parent; width: 15; height: 15; name: "grip"; color: handle.color }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        function at(m) { return mapToItem(handle.sorter.view, m.x, m.y).y }
        onPressed: function(m) { handle.sorter.start(handle.index, at(m), handle.row, handle.low, handle.high) }
        onPositionChanged: function(m) { if (pressed) handle.sorter.pointer = at(m) }
        onReleased: handle.sorter.finish(true)
        onCanceled: handle.sorter.finish(false)
    }
}
