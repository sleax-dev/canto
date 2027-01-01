import QtQuick

// Three moving bars beside the song that is playing. Anything that moves makes the whole window draw
// again, so they take 20 steps a second instead of every frame of the screen, and none out of sight.
Item {
    id: eqBars
    property bool playing: false
    property color barColor: Theme.accent
    property real time: 0
    width: 14
    height: 14

    Timer {
        interval: 50
        repeat: true
        running: eqBars.playing && eqBars.visible && !Theme.reducedMotion && Qt.application.state !== Qt.ApplicationHidden
        onTriggered: {
            var window = eqBars.Window.window, p = eqBars.mapToItem(null, 0, 0)
            if (window && window.visible && p.y > -14 && p.y < window.height && p.x < window.width) eqBars.time += 0.05
        }
    }
    Row {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
        spacing: 2
        Repeater {
            model: [[3, 13, 0.76], [4, 14, 0.58], [3, 11, 0.88]] // lowest, highest, seconds up and down
            Rectangle {
                width: 3
                height: eqBars.playing ? modelData[0] + (modelData[1] - modelData[0]) * (0.5 + 0.5 * Math.cos(eqBars.time / modelData[2] * 2 * Math.PI)) : 3
                radius: 1.5
                anchors.bottom: parent.bottom
                color: eqBars.barColor
            }
        }
    }
}
