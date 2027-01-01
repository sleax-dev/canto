pragma Singleton
import QtQuick

// Names anywhere in the app lead to their page; Main.qml does the navigating
QtObject {
    signal artistRequested(var item) // a track or an album
    signal albumRequested(var track)
    signal coverRequested(string url, string title)

    // A song held with the mouse, and the place it would be dropped on (SongArea, DropSpot)
    property var dragSong: null
    property point dragPoint
    property var dropSpot: null
    function drop() {
        var song = dragSong, spot = dropSpot
        dragSong = null; dropSpot = null
        if (spot) spot.dropped(song)
    }
    // Names of the icons in the narrow sidebar
    property string tip: ""
    property point tipAt

    // The selected sidebar row; the highlight glides to it
    property Item sidebarRow: null

    // The pointer rests on a card or a row: its page is probably next
    signal likelyNext(var item)
    property var resting: null
    property Timer rest: Timer { interval: 110; onTriggered: if (Nav.resting) Nav.likelyNext(Nav.resting) }
    function hover(item, on) {
        if (on) { resting = item; rest.restart() }
        else if (resting === item) { resting = null; rest.stop() }
    }
}
