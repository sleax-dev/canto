pragma Singleton
import QtQuick

// Names anywhere in the app lead to their page; Main.qml does the navigating
QtObject {
    signal artistRequested(var item) // a track or an album
    signal albumRequested(var track)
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
