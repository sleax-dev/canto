import QtQuick

// Right-hand panel: lyrics or the queue, next to the page (over it in narrow windows)
Item {
    id: panel
    property Item backdropSource: null
    property string mode: "lyrics" // "lyrics" | "queue"
    property real bottomRadius: 0
    property var currentTrack: ({})
    property var lyricsData: ({ synced: false, lines: [] })
    property real positionMs: 0
    property bool isPlaying: false
    property bool previewing: false
    property bool reducedMotion: false
    property var queue: []
    property var history: []
    property bool autoplayEnabled: true

    signal seekTo(real ms)
    signal playQueueIndex(int index)
    signal removeQueueIndex(int index)
    signal moveQueueItem(int from, int to)
    signal playHistoryTrack(var track)
    signal clearQueue()
    signal toggleAutoplay()

    BlurPanel {
        width: parent.width + panel.x * 0; height: parent.height
        backdropSource: panel.backdropSource
        bottomRightRadius: panel.bottomRadius
    }
    Rectangle { anchors { top: parent.top; bottom: parent.bottom; left: parent.left } width: 1; color: Theme.hairline }
    MouseArea { anchors.fill: parent }

    LyricsView {
        anchors { fill: parent; leftMargin: 20; rightMargin: 14 }
        visible: panel.mode === "lyrics"
        active: panel.visible && visible
        lyrics: panel.lyricsData
        positionMs: panel.positionMs
        isPlaying: panel.isPlaying
        hasTrack: !!panel.currentTrack.title
        reducedMotion: panel.reducedMotion
        timingValid: !panel.previewing
        fontPx: Math.round(21 * Theme.lyricsScale)
        textColor: Theme.dark ? "#FFFFFF" : "#1D1D1F"
        anchor: 0.14
        onSeekTo: function(ms) { panel.seekTo(ms) }
    }
    QueueList {
        anchors.fill: parent
        visible: panel.mode === "queue"
        queue: panel.queue
        history: panel.history
        autoplayEnabled: panel.autoplayEnabled
        onPlayIndex: function(i) { panel.playQueueIndex(i) }
        onRemoveIndex: function(i) { panel.removeQueueIndex(i) }
        onMoveIndex: function(a, b) { panel.moveQueueItem(a, b) }
        onPlayHistory: function(t) { panel.playHistoryTrack(t) }
        onClearQueue: panel.clearQueue()
        onToggleAutoplay: panel.toggleAutoplay()
    }
}
