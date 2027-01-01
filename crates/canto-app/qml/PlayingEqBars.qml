import QtQuick

// Three moving bars beside the song that is playing
Item {
    id: eqBars
    property bool playing: false
    property color barColor: Theme.accent
    width: 14
    height: 14

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        spacing: 2

        Repeater {
            model: [
                { minH: 3, maxH: 13, dur: 380 },
                { minH: 4, maxH: 14, dur: 290 },
                { minH: 3, maxH: 11, dur: 440 }
            ]
            delegate: Rectangle {
                id: bar
                width: 3
                height: eqBars.playing ? modelData.maxH : 3
                radius: 1.5
                anchors.bottom: parent.bottom
                color: eqBars.barColor

                SequentialAnimation on height {
                    running: eqBars.playing && eqBars.visible
                    loops: Animation.Infinite
                    NumberAnimation { to: modelData.minH; duration: modelData.dur; easing.type: Easing.InOutSine }
                    NumberAnimation { to: modelData.maxH; duration: modelData.dur; easing.type: Easing.InOutSine }
                }
            }
        }
    }
}
