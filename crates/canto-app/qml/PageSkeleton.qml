import QtQuick

// What a page looks like before its content is there: same places, same sizes, one shared pulse.
// kind: "home" | "editorial" | "songs" | "artist" | "search"
Item {
    id: root
    property string kind: "editorial"
    property real tile: 180
    property real big: 260 // width of the large cards on top
    property int rows: 8
    property real rowHeight: 54
    property bool covers: true
    // The width comes from the page only: if the bones could widen it, each round would add more bones
    implicitWidth: 0
    implicitHeight: bones.implicitHeight
    Accessible.name: qsTr("Loading")

    SequentialAnimation on opacity {
        running: root.visible
        loops: Animation.Infinite
        NumberAnimation { from: 1; to: 0.5; duration: 750; easing.type: Easing.InOutSine }
        NumberAnimation { from: 0.5; to: 1; duration: 750; easing.type: Easing.InOutSine }
    }

    component Bone: Rectangle { radius: 5; color: Theme.bgSurface2 }
    component Lines: Column {
        property real full: 100
        spacing: 7
        Bone { width: parent.full * 0.72; height: 11 }
        Bone { width: parent.full * 0.46; height: 10 }
    }
    component Tiles: Column {
        property real side: 180
        property real space: 900
        spacing: 14
        Bone { width: 190; height: 18 }
        Row {
            spacing: 20
            Repeater {
                model: Math.max(1, Math.floor((parent.parent.space + 20) / (parent.parent.side + 20)))
                Column { id: one; readonly property real side: parent.parent.side; spacing: 10; Bone { width: one.side; height: width; radius: 8 } Lines { full: one.side } }
            }
        }
    }

    Column {
        id: bones
        width: root.width
        spacing: 30

        // Large cards: Home's tall picks, or the wide heroes of Apple's own pages
        Row {
            visible: root.kind === "home" || root.kind === "editorial"
            spacing: 20
            Repeater {
                model: Math.max(1, Math.floor((root.width + 20) / (root.big + 20)))
                Bone { width: root.big; height: root.kind === "home" ? root.big * 4 / 3 : root.big * 0.62; radius: 12 }
            }
        }
        // Artist: the song grid. Search: best result beside the songs
        Row {
            visible: root.kind === "artist" || root.kind === "search"
            spacing: 28
            Bone { visible: root.kind === "search"; width: 290; height: 216; radius: 12 }
            Grid {
                id: songs
                readonly property real room: root.width - (root.kind === "search" ? 318 : 0)
                columns: root.kind === "artist" && root.width >= 940 ? 3 : 2
                columnSpacing: 20; rowSpacing: 12
                Repeater {
                    model: songs.columns * (root.kind === "artist" ? 3 : 4)
                    Row {
                        width: (songs.room - (songs.columns - 1) * 20) / songs.columns
                        spacing: 12
                        Bone { width: 42; height: 42 }
                        Lines { anchors.verticalCenter: parent.verticalCenter; full: parent.width * 0.7 }
                    }
                }
            }
        }
        Tiles { visible: root.kind !== "songs"; side: root.tile; space: root.width }
        Tiles { visible: root.kind === "home" || root.kind === "editorial"; side: root.tile; space: root.width }

        // Songs of an album or playlist
        Column {
            visible: root.kind === "songs"
            Repeater {
                model: root.kind === "songs" ? root.rows : 0
                Item {
                    width: root.width; height: root.rowHeight
                    Bone { id: lead; x: 8; anchors.verticalCenter: parent.verticalCenter; width: root.covers ? 40 : 16; height: root.covers ? 40 : 12 }
                    Lines { visible: root.covers; x: 60; anchors.verticalCenter: parent.verticalCenter; full: 220 + (index * 53) % 110 }
                    Bone { visible: !root.covers; x: 44; anchors.verticalCenter: parent.verticalCenter; width: 130 + (index * 47) % 120; height: 12 }
                    Bone { anchors { right: parent.right; rightMargin: 44; verticalCenter: parent.verticalCenter } width: 30; height: 11 }
                }
            }
        }
    }
}
