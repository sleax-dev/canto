import QtQuick

// The mouse over a song: a click plays it, the right button opens its menu, and it can be dragged
// onto a playlist, the queue or the player (DropSpot).
MouseArea {
    id: area
    property var song: null
    property point pressedAt
    property bool dragged: false
    signal picked()
    signal menuRequested(real gx, real gy)

    hoverEnabled: true
    onContainsMouseChanged: if (song) Nav.hoverSong(song, containsMouse)
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onPressed: function(m) {
        pressedAt = Qt.point(m.x, m.y)
        dragged = false
        // A mouse drags the song; a finger still scrolls the page
        preventStealing = m.source === Qt.MouseEventNotSynthesized && m.button === Qt.LeftButton
    }
    onPositionChanged: function(m) {
        if (!(pressedButtons & Qt.LeftButton) || !preventStealing || !song || !song.id) return
        if (!dragged && Math.abs(m.x - pressedAt.x) + Math.abs(m.y - pressedAt.y) < 12) return
        if (!dragged) { dragged = true; Nav.dragSong = song }
        Nav.dragPoint = mapToItem(null, m.x, m.y)
    }
    onReleased: if (dragged) Nav.drop()
    onCanceled: if (dragged) { Nav.dropSpot = null; Nav.dragSong = null }
    onClicked: function(m) {
        if (dragged) return
        if (m.button !== Qt.RightButton) { picked(); return }
        var p = mapToItem(null, m.x, m.y)
        menuRequested(p.x, p.y)
    }
}
