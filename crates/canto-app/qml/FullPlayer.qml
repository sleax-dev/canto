import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

// Full-window Now Playing: artwork and controls on the left, lyrics or queue on the right
Item {
    id: overlay
    property bool open: false
    property bool reducedMotion: false
    property var currentTrack: ({})
    property bool isPlaying: false
    property real positionMs: 0
    property real durationMs: 0
    property real volume: 0.85
    property bool previewing: false
    property bool shuffleEnabled: false
    property int repeatMode: 0
    property var lyricsData: ({ synced: false, lines: [] })
    property var queueTracks: []
    property var historyTracks: []
    property bool autoplayEnabled: true
    property bool showLyrics: true
    property bool showQueue: false
    readonly property bool sideVisible: showLyrics || showQueue
    // A screen turned on its side: the words go below the cover instead of beside it
    readonly property bool upright: height > width * 1.25
    readonly property color soft: Qt.rgba(1, 1, 1, 0.14)
    readonly property var pal: currentTrack.palette || ["#3A3A40", "#26262B", "#55555E", "#17171A"]

    signal closeRequested()
    signal miniPlayerRequested()
    signal togglePlayPause()
    signal previousTrack()
    signal nextTrack()
    signal seekTo(real ms)
    signal volumeChangedByUser(real v)
    signal toggleFavorite()
    signal toggleShuffle()
    signal cycleRepeat()
    signal playQueueIndex(int idx)
    signal removeQueueIndex(int idx)
    signal moveQueueItem(int from, int to)
    signal playHistoryTrack(var track)
    signal clearQueue()
    signal toggleAutoplay()
    signal openTrackMenu(var track, real gx, real gy)
    signal windowDragRequested()
    property string look: "cover" // "cover", "immersive" or "vinyl"
    signal lookPicked(string look)
    property string queueTitle: ""
    property bool audible: true // the words wait for the sound
    readonly property bool immersive: look === "immersive" && !!currentTrack.artworkUrl && GraphicsInfo.api !== GraphicsInfo.Software

    visible: opacity > 0.01
    opacity: open ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    // ---- backdrop: the cover, blurred and slowly moving. A new cover fades in over the old one.
    readonly property string artUrl: currentTrack.artworkUrl || ""
    onArtUrlChanged: {
        if (nextArt.status === Image.Ready) shownArt.source = nextArt.source
        fadeArt.stop()
        nextArt.opacity = 0
        nextArt.source = artUrl
    }
    Item {
        id: artStack
        width: 256; height: 256
        visible: false
        layer.enabled: true
        Image { id: shownArt; anchors.fill: parent; fillMode: Image.PreserveAspectCrop }
        Image {
            id: nextArt
            anchors.fill: parent
            opacity: 0
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            onStatusChanged: if (status === Image.Ready) fadeArt.restart()
            NumberAnimation { id: fadeArt; target: nextArt; property: "opacity"; to: 1; duration: 900; easing.type: Easing.InOutQuad }
        }
    }
    MultiEffect {
        id: blurredArt
        width: 256; height: 256
        visible: overlay.visible
        source: artStack
        blurEnabled: true; blur: 1.0; blurMax: 64
        saturation: 0.3
        autoPaddingEnabled: false
    }
    ShaderEffectSource { id: artTexture; visible: false; live: overlay.visible; sourceItem: blurredArt; hideSource: true }
    Rectangle { anchors.fill: parent; color: Qt.darker(overlay.pal[0], 1.8); Behavior on color { ColorAnimation { duration: 900 } } }
    ShaderEffect {
        id: mesh
        anchors.fill: parent
        visible: GraphicsInfo.api !== GraphicsInfo.Software
        property variant artTex: artTexture
        // Counted here, not by a UniformAnimator: that one falls back to 0 whenever another value
        // below changes (pause, next song), and the whole backdrop jumps
        property real u_time: 0.0
        property real u_intensity: overlay.isPlaying ? 1.0 : 0.7
        property real u_hasArt: overlay.artUrl && (shownArt.status === Image.Ready || nextArt.status === Image.Ready) ? 1.0 : 0.0
        property color u_colorA: overlay.pal[0]
        property color u_colorB: overlay.pal[1]
        property color u_colorC: overlay.pal[2]
        property color u_colorD: overlay.pal[3]
        Behavior on u_intensity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
        Behavior on u_hasArt { NumberAnimation { duration: 900; easing.type: Easing.InOutQuad } }
        Behavior on u_colorA { ColorAnimation { duration: 900 } }
        Behavior on u_colorB { ColorAnimation { duration: 900 } }
        Behavior on u_colorC { ColorAnimation { duration: 900 } }
        Behavior on u_colorD { ColorAnimation { duration: 900 } }
        fragmentShader: "qrc:/canto/shaders/ambient_mesh.frag.qsb"
        // So slow that 30 steps a second look the same as 240, at a fraction of the GPU work
        Timer {
            interval: 33; repeat: true
            running: overlay.visible && overlay.isPlaying && !overlay.reducedMotion // a paused song holds its light still
            onTriggered: mesh.u_time += 0.033 * 4.9
        }
    }
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.18) }

    // ---- the cover without edges: as large as the window, dissolving into the backdrop
    Item {
        id: bigArt
        visible: opacity > 0.01
        opacity: overlay.immersive && overlay.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.InOutQuad } }
        height: leftPane.height
        width: overlay.sideVisible && !overlay.upright ? parent.width * 0.60 : parent.width
        Behavior on width { enabled: !overlay.reducedMotion; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Image {
            id: bigImage
            anchors.fill: parent
            source: overlay.immersive && overlay.visible ? String(overlay.currentTrack.artworkUrl).replace("/600x600bb.", "/1400x1400bb.") : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            retainWhileLoading: true
            layer.enabled: true
            layer.effect: ShaderEffect {
                property real u_right: overlay.sideVisible && !overlay.upright ? 0.50 : 1.0
                property real u_bottom: 0.38
                fragmentShader: "qrc:/canto/shaders/melt.frag.qsb"
            }
        }
    }
    MouseArea { anchors.fill: parent } // keeps clicks off the page behind
    // Only the top strip moves the window: a near miss on a slider must not
    MouseArea { anchors { left: parent.left; right: parent.right; top: parent.top } height: 56; onPressed: overlay.windowDragRequested() }

    // ---- corners
    Capsule {
        anchors { left: parent.left; top: parent.top; margins: 16 }
        width: 76
        CapsuleButton { icon: "close"; label: qsTr("Close full player"); onClicked: overlay.closeRequested() }
        CapsuleButton { icon: "miniplayer"; label: qsTr("Mini player"); onClicked: overlay.miniPlayerRequested() }
    }
    Capsule {
        anchors { right: parent.right; top: parent.top; margins: 16 }
        width: 196
        spacing: 6
        CapsuleButton { icon: "volume-mute"; label: qsTr("Mute"); onClicked: overlay.volumeChangedByUser(0) }
        Scrubber {
            anchors.verticalCenter: parent.verticalCenter
            width: 104; height: 16
            thickness: 5
            label: qsTr("Volume")
            value: overlay.volume
            track: Qt.rgba(1, 1, 1, 0.26); fill: "#FFFFFF"
            onMoved: function(v) { overlay.volumeChangedByUser(v) }
        }
        CapsuleButton { icon: "volume"; label: qsTr("Maximum volume"); onClicked: overlay.volumeChangedByUser(1) }
        WheelHandler { target: null; onWheel: function(ev) { overlay.volumeChangedByUser(Math.max(0, Math.min(1, overlay.volume + (ev.angleDelta.y > 0 ? 0.05 : -0.05)))) } }
    }
    Capsule {
        anchors { right: parent.right; bottom: parent.bottom; margins: 16 }
        width: 76
        z: 5
        CapsuleButton { icon: "lyrics"; label: qsTr("Lyrics"); on: overlay.showLyrics; onClicked: { overlay.showLyrics = !overlay.showLyrics; overlay.showQueue = false } }
        CapsuleButton { icon: "queue"; label: qsTr("Up Next"); on: overlay.showQueue; onClicked: { overlay.showQueue = !overlay.showQueue; overlay.showLyrics = false } }
    }

    Capsule {
        anchors { left: parent.left; bottom: parent.bottom; margins: 16 }
        width: 110
        z: 5
        CapsuleButton { icon: "picture"; label: qsTr("Cover"); on: overlay.look === "cover"; onClicked: overlay.lookPicked("cover") }
        CapsuleButton { icon: "picture-melt"; label: qsTr("Immersive"); on: overlay.look === "immersive"; onClicked: overlay.lookPicked("immersive") }
        CapsuleButton { icon: "disc"; label: qsTr("Record"); on: overlay.look === "vinyl"; onClicked: overlay.lookPicked("vinyl") }
    }

    // ---- artwork and controls
    Item {
        id: leftPane
        width: overlay.sideVisible && !overlay.upright ? parent.width * 0.46 : parent.width
        height: !overlay.sideVisible || !overlay.upright ? parent.height : overlay.immersive ? parent.height * 0.5 : player.height + 110
        Behavior on width { enabled: !overlay.reducedMotion; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: !overlay.reducedMotion && overlay.upright; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

        Column {
            id: player
            // Cover size follows both window directions, so the controls never run off the bottom
            readonly property real cover: Math.max(180, overlay.upright ? Math.min(overlay.width * 0.66, overlay.height * (overlay.sideVisible ? 0.30 : 0.36), 640)
                                                                     : Math.min(leftPane.width * 0.66, overlay.height - 300, 460))
            anchors.horizontalCenter: parent.horizontalCenter
            // Without edges it rests at the bottom, above the corner buttons
            y: overlay.immersive ? leftPane.height - height - (overlay.sideVisible && overlay.upright ? 20 : 62) : (leftPane.height - height) / 2
            width: cover
            spacing: 0

            Vinyl {
                visible: overlay.look === "vinyl"
                width: player.cover * 0.94
                cover: overlay.currentTrack.artworkUrl || ""
                playing: overlay.isPlaying && overlay.open
                still: overlay.reducedMotion
                progress: overlay.durationMs > 0 ? overlay.positionMs / overlay.durationMs : 0
            }
            Item {
                visible: overlay.look === "cover" || (overlay.look === "immersive" && !overlay.immersive)
                width: player.cover; height: width
                scale: overlay.isPlaying ? 1.0 : 0.94
                Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                ShaderEffect {
                    visible: GraphicsInfo.api !== GraphicsInfo.Software
                    x: -70; y: -52
                    width: parent.width + 140; height: parent.height + 140
                    property real u_radius: 10
                    property real u_sigma: 24
                    property real u_opacity: 0.30
                    property size u_boxSize: Qt.size(parent.width, parent.height)
                    property size u_totalSize: Qt.size(width, height)
                    fragmentShader: "qrc:/canto/shaders/soft_shadow.frag.qsb"
                }
                Rectangle { anchors.fill: parent; radius: 10; color: Qt.rgba(1, 1, 1, 0.10); SfIcon { anchors.centerIn: parent; width: 64; height: 64; name: "music"; color: Qt.rgba(1, 1, 1, 0.3) } }
                RoundedImage { anchors.fill: parent; radius: 10; source: overlay.currentTrack.artworkUrl || "" }
            }

            Item { width: 1; height: 18 }

            RowLayout {
                width: parent.width
                spacing: 8
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text { Layout.fillWidth: true; text: overlay.currentTrack.title || qsTr("Nothing is playing"); font.family: Theme.fontFamily; font.pixelSize: 15; font.weight: Font.DemiBold; color: "#FFFFFF"; elide: Text.ElideRight }
                    TrackLine { Layout.fillWidth: true; track: overlay.currentTrack; pixelSize: 14; color: Qt.rgba(1, 1, 1, 0.68) }
                }
                IconButton {
                    readonly property bool on: Theme.isFavorite(overlay.currentTrack)
                    enabled: !!overlay.currentTrack.id
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28
                    icon: on ? "star-fill" : "star"; label: qsTr("Favorite")
                    iconSize: 15; iconColor: "#FFFFFF"; fill: overlay.soft; hoverFill: Qt.rgba(1, 1, 1, 0.24)
                    onClicked: overlay.toggleFavorite()
                }
                IconButton {
                    enabled: !!overlay.currentTrack.id
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28
                    icon: "more"; label: qsTr("More")
                    iconSize: 16; iconColor: "#FFFFFF"; fill: overlay.soft; hoverFill: Qt.rgba(1, 1, 1, 0.24)
                    onClicked: function(gx, gy) { overlay.openTrackMenu(overlay.currentTrack, gx, gy) }
                }
            }

            Item { width: 1; height: 10 }

            Scrubber {
                id: progress
                width: parent.width
                thickness: 5
                live: false
                label: qsTr("Progress")
                value: overlay.durationMs > 0 ? overlay.positionMs / overlay.durationMs : 0
                track: Qt.rgba(1, 1, 1, 0.22); fill: Qt.rgba(1, 1, 1, 0.85)
                onMoved: function(v) { if (overlay.durationMs > 0) overlay.seekTo(v * overlay.durationMs) }
            }
            Item {
                width: parent.width; height: 16
                Text { anchors.left: parent.left; text: Theme.formatTime(overlay.durationMs * progress.shown); font: remaining.font; color: Qt.rgba(1, 1, 1, 0.55) }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    // What is heard, not what Apple could deliver: its web stream is AAC whatever the catalog says
                    text: overlay.previewing ? qsTr("Preview") : overlay.currentTrack.source === "local" ? overlay.currentTrack.qualityBadge || "" : ""
                    font: remaining.font; color: Qt.rgba(1, 1, 1, 0.55)
                }
                Text { id: remaining; anchors.right: parent.right; text: "-" + Theme.formatTime(overlay.durationMs * (1 - progress.shown)); font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.Medium; font.features: ({ "tnum": 1 }); color: Qt.rgba(1, 1, 1, 0.55) }
            }

            Item { width: 1; height: 12 }

            RowLayout {
                width: parent.width
                IconButton { icon: "shuffle"; label: qsTr("Shuffle"); iconSize: 16; iconColor: "#FFFFFF"; fill: overlay.shuffleEnabled ? Qt.rgba(1, 1, 1, 0.28) : "transparent"; hoverFill: overlay.soft; onClicked: overlay.toggleShuffle() }
                Item { Layout.fillWidth: true }
                IconButton { Layout.preferredWidth: 46; Layout.preferredHeight: 46; icon: "prev"; label: qsTr("Previous"); iconSize: 28; iconColor: "#FFFFFF"; hoverFill: overlay.soft; onClicked: overlay.previousTrack() }
                Item { Layout.preferredWidth: player.cover * 0.05 }
                IconButton { Layout.preferredWidth: 54; Layout.preferredHeight: 54; icon: overlay.isPlaying ? "pause" : "play"; label: overlay.isPlaying ? qsTr("Pause") : qsTr("Play"); iconSize: 34; iconColor: "#FFFFFF"; hoverFill: overlay.soft; onClicked: overlay.togglePlayPause() }
                Item { Layout.preferredWidth: player.cover * 0.05 }
                IconButton { Layout.preferredWidth: 46; Layout.preferredHeight: 46; icon: "next"; label: qsTr("Next"); iconSize: 28; iconColor: "#FFFFFF"; hoverFill: overlay.soft; onClicked: overlay.nextTrack() }
                Item { Layout.fillWidth: true }
                IconButton { icon: overlay.repeatMode === 2 ? "repeat-one" : "repeat"; label: qsTr("Repeat"); iconSize: 16; iconColor: "#FFFFFF"; fill: overlay.repeatMode > 0 ? Qt.rgba(1, 1, 1, 0.28) : "transparent"; hoverFill: overlay.soft; onClicked: overlay.cycleRepeat() }
            }
        }
    }

    // ---- lyrics / queue
    Item {
        id: sidePane
        x: overlay.upright ? parent.width * 0.08 : leftPane.width
        y: overlay.upright ? leftPane.height : 0
        width: Math.max(0, parent.width * (overlay.upright ? 0.92 : 0.95) - x)
        height: Math.max(0, parent.height - y)
        opacity: overlay.sideVisible ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 240 } }

        LyricsView {
            // Clear of the corner buttons, so no line runs under them
            anchors { fill: parent; topMargin: overlay.upright ? 10 : 58; bottomMargin: 58 }
            visible: overlay.showLyrics
            active: overlay.open && overlay.showLyrics
            lyrics: overlay.lyricsData
            positionMs: overlay.positionMs
            isPlaying: overlay.isPlaying && overlay.audible
            hasTrack: !!overlay.currentTrack.title
            reducedMotion: overlay.reducedMotion
            timingValid: !overlay.previewing
            fontPx: Math.round(Theme.lyricsScale * Math.max(24, Math.min(46, overlay.width * (overlay.upright ? 0.036 : 0.030))))
            sidePadding: 14
            anchor: overlay.upright ? 0.10 : 0.22
            onSeekTo: function(ms) { overlay.seekTo(ms) }
        }
        QueueList {
            anchors { fill: parent; topMargin: overlay.upright ? 10 : 56; bottomMargin: 56 }
            visible: overlay.showQueue
            textColor: "#FFFFFF"
            current: overlay.currentTrack
            isPlaying: overlay.isPlaying
            from: overlay.queueTitle
            leftMs: Math.round(Math.max(0, overlay.durationMs - overlay.positionMs) / 20000) * 20000
            queue: overlay.queueTracks
            history: overlay.historyTracks
            autoplayEnabled: overlay.autoplayEnabled
            onPlayIndex: function(i) { overlay.playQueueIndex(i) }
            onRemoveIndex: function(i) { overlay.removeQueueIndex(i) }
            onMoveIndex: function(a, b) { overlay.moveQueueItem(a, b) }
            onPlayHistory: function(t) { overlay.playHistoryTrack(t) }
            onClearQueue: overlay.clearQueue()
            onToggleAutoplay: overlay.toggleAutoplay()
        }
    }

    component Capsule: Rectangle {
        default property alias content: inner.data
        property alias spacing: inner.spacing
        height: 34
        radius: 17
        color: overlay.soft
        MouseArea { anchors.fill: parent }
        Row { id: inner; anchors { fill: parent; leftMargin: 4; rightMargin: 4 } }
    }
    component CapsuleButton: IconButton {
        property bool on: false
        anchors.verticalCenter: parent.verticalCenter
        width: 34; height: 28
        iconSize: 16
        iconColor: on ? "#1C1C1E" : "#FFFFFF"
        fill: on ? Qt.rgba(1, 1, 1, 0.92) : "transparent"
        hoverFill: on ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.16)
    }
}
