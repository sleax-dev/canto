import QtQuick

// One place in a HorizontalShelf. What belongs there is made once scrolling comes near it, and then stays.
Loader {
    property HorizontalShelf host
    property int column: 0
    property real cell: 0
    // Not x: a Row only gives that out after everything has been made
    readonly property real place: column * (cell + host.spacing)
    width: cell
    active: host.open && place < host.reach
    asynchronous: place > host.width // out of sight there is time
}
