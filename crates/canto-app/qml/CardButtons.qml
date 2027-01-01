import QtQuick

// Play and More on a cover. A page holds hundreds of covers but there is one pointer, so the buttons are
// made when it arrives and go when they have faded.
Loader {
    id: buttons
    property bool shown: false
    property real margin: 8
    property bool above: false // at the top of the cover instead of the bottom
    readonly property bool hovered: !!item && item.hovered
    signal played()
    signal menuRequested(real gx, real gy)

    anchors.fill: parent
    active: shown || opacity > 0
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 140 } }
    sourceComponent: Item {
        readonly property bool hovered: play.containsMouse || more.containsMouse
        IconButton {
            id: play
            x: buttons.margin
            y: buttons.above ? buttons.margin : parent.height - height - buttons.margin
            icon: "play"; iconSize: 16; iconColor: "#FFFFFF"; label: qsTr("Play")
            fill: Qt.rgba(0.12, 0.12, 0.13, 0.72); hoverFill: Qt.rgba(0.30, 0.30, 0.32, 0.92)
            onClicked: buttons.played()
        }
        IconButton {
            id: more
            x: parent.width - width - buttons.margin
            y: play.y
            icon: "more"; iconSize: 17; iconColor: "#FFFFFF"; label: qsTr("More")
            fill: Qt.rgba(0.12, 0.12, 0.13, 0.72); hoverFill: Qt.rgba(0.30, 0.30, 0.32, 0.92)
            onClicked: function(gx, gy) { buttons.menuRequested(gx, gy) }
        }
    }
}
