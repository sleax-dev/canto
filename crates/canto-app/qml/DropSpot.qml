import QtQuick

// A place where a dragged song can be let go; `label` tells beforehand what will happen
Item {
    id: spot
    property string label: ""
    property real radius: 6
    signal dropped(var song)
    readonly property bool under: {
        if (Nav.dragSong === null || !label || !visible || !enabled) return false
        var p = mapFromItem(null, Nav.dragPoint.x, Nav.dragPoint.y)
        return p.x >= 0 && p.y >= 0 && p.x < width && p.y < height
    }
    onUnderChanged: {
        if (under) Nav.dropSpot = spot
        else if (Nav.dropSpot === spot) Nav.dropSpot = null
    }
    anchors.fill: parent
    Rectangle { anchors.fill: parent; visible: spot.under; radius: spot.radius; color: Theme.accentSoft; border.width: 2; border.color: Theme.accent }
}
