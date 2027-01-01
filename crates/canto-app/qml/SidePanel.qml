import QtQuick

// Right-hand panel: lyrics or the queue, next to the page (over it in narrow windows)
Item {
    id: panel
    property Item backdropSource: null
    property string mode: "lyrics" // "lyrics" | "queue" | "song"
    property string queueTitle: ""
    property bool audible: true // the words wait for the sound
    property real durationMs: 0
    property var credits: ({})
    property bool signedIn: false
    signal creditsRequested(string songId)
    signal radioRequested(var track)
    signal favoriteRequested()
    signal songMenuRequested(real gx, real gy)
    signal songDropped(var song)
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
        isPlaying: panel.isPlaying && panel.audible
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
        current: panel.currentTrack
        isPlaying: panel.isPlaying
        from: panel.queueTitle
        leftMs: Math.round(Math.max(0, panel.durationMs - panel.positionMs) / 20000) * 20000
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
    SongPanel {
        anchors.fill: parent
        visible: panel.mode === "song"
        track: panel.currentTrack
        next: panel.queue.length ? panel.queue[0] : null
        credits: panel.credits
        signedIn: panel.signedIn
        onCreditsRequested: function(id) { panel.creditsRequested(id) }
        onRadioRequested: function(t) { panel.radioRequested(t) }
        onFavoriteRequested: panel.favoriteRequested()
        onMenuRequested: function(gx, gy) { panel.songMenuRequested(gx, gy) }
        onNextClicked: panel.playQueueIndex(0)
    }
    DropSpot { visible: panel.mode === "queue"; label: qsTr("Add to Queue"); radius: 0; onDropped: function(song) { panel.songDropped(song) } }
}
