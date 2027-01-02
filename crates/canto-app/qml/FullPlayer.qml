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
    // A screen turned on its side: one column. Words or the queue take the middle, the cover
    // becomes small above them and the controls stay below
    readonly property bool upright: height > width * 1.25
    readonly property color soft: Qt.rgba(1, 1, 1, 0.14)
    readonly property var ownPal: currentTrack.palette || ["#3A3A40", "#26262B", "#55555E", "#17171A"]
    readonly property real grey: Theme.greyness(ownPal)
    // Follows the covers, which fade into each other: at once it would leave a grey moment between two songs
    property real toned: grey
    Behavior on toned { NumberAnimation { duration: 900; easing.type: Easing.InOutQuad } }
    readonly property var pal: {
        if (grey <= 0) return ownPal
        var tones = [[0, 0.68, 0.50], [0.90, 0.62, 0.30], [0.05, 0.62, 0.74], [0.95, 0.55, 0.12]]
        return tones.map(function(t, i) {
            var c = Qt.darker(ownPal[i] || "#26262B", 1.0), k = grey, n = Qt.hsva((Theme.toneHue + t[0]) % 1, t[1], t[2], 1)
            return Qt.rgba(c.r + (n.r - c.r) * k, c.g + (n.g - c.g) * k, c.b + (n.b - c.b) * k, 1)
        })
    }

    signal closeRequested()
    signal miniPlayerRequested()
    signal togglePlayPause()
    signal previousTrack()
    signal nextTrack()
    signal seekTo(real ms)
    signal volumeChangedByUser(real v)
    signal toggleMute()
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
    // Chosen while the player is open, this look waits for its large picture; the cover stays until then
    property bool largeReady: true
    onLookChanged: largeReady = !open || look !== "immersive"
    onOpenChanged: if (!open) largeReady = true
    readonly property bool immersive: look === "immersive" && largeReady && !!currentTrack.artworkUrl && GraphicsInfo.api !== GraphicsInfo.Software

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
        colorization: overlay.toned * 0.72
        colorizationColor: Theme.tone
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
        // Quick: the small cover is gone already, and a long fade would leave its place empty
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
        height: overlay.upright ? player.mix(Math.min(player.titleTop + 60, width * 1.5), player.banner) : parent.height
        width: overlay.sideVisible && !overlay.upright ? parent.width * 0.60 : parent.width
        Behavior on width { enabled: !overlay.reducedMotion; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        // The next song's picture loads behind and then fades in over this one
        readonly property string wanted: overlay.look === "immersive" && overlay.visible ? String(overlay.currentTrack.artworkUrl).replace("/600x600bb.", "/1400x1400bb.") : ""
        property bool second: false // which of the two is in front
        function arrived(which) {
            overlay.largeReady = true
            if (which === second || !wanted) return
            second = which
            fadeLarge.target = which ? largeB : largeA
            fadeLarge.restart()
        }
        onWantedChanged: {
            fadeLarge.complete()
            if (!wanted) { largeA.source = largeB.source = ""; return }
            var back = second ? largeA : largeB
            back.opacity = 0
            back.source = wanted
            if (back.status === Image.Ready) arrived(!second)
        }
        NumberAnimation {
            id: fadeLarge
            property: "opacity"; from: 0; to: 1
            duration: overlay.reducedMotion ? 1 : 650
            easing.type: Easing.InOutQuad
            onFinished: { var old = bigArt.second ? largeA : largeB; old.opacity = 0; old.source = "" }
        }
        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.effect: ShaderEffect {
                property real u_right: overlay.sideVisible && !overlay.upright ? 0.50 : 1.0
                property real u_bottom: 0.38
                fragmentShader: "qrc:/canto/shaders/melt.frag.qsb"
            }
            LargeCover { id: largeA; z: bigArt.second ? 0 : 1; onStatusChanged: if (status === Image.Ready || status === Image.Error) bigArt.arrived(false) }
            LargeCover { id: largeB; z: bigArt.second ? 1 : 0; onStatusChanged: if (status === Image.Ready || status === Image.Error) bigArt.arrived(true) }
        }
    }
    component LargeCover: Image { anchors.fill: parent; opacity: 0; fillMode: Image.PreserveAspectCrop; asynchronous: true }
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
        WheelHandler { target: null; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: function(ev) { level.scroll(ev) } }
        VolumeControl {
            id: level
            anchors.verticalCenter: parent.verticalCenter
            volume: overlay.volume
            length: 112
            buttonHeight: 28
            thickness: 5
            iconColor: "#FFFFFF"; fill: "#FFFFFF"; track: Qt.rgba(1, 1, 1, 0.26)
            onChanged: function(v) { overlay.volumeChangedByUser(v) }
            onMuteToggled: overlay.toggleMute()
        }
        CapsuleButton { icon: "volume"; label: qsTr("Maximum volume"); onClicked: overlay.volumeChangedByUser(1) }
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
        height: parent.height
        Behavior on width { enabled: !overlay.reducedMotion; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

        Item {
            id: player
            // 0: large cover, 1: small cover above the words (upright only)
            property real small: overlay.upright && overlay.sideVisible ? 1 : 0
            Behavior on small { enabled: !overlay.reducedMotion; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
            function mix(large, small) { return large + (small - large) * player.small }
            // Text and buttons grow with the column
            readonly property real k: overlay.upright ? Math.max(1, Math.min(1.9, width / 480)) : 1
            readonly property real below: 18 * k + titleRow.height + 10 * k + times.height + progress.height + 12 * k + keys.height
            // Cover size follows both window directions, so the controls never run off the bottom
            readonly property real cover: overlay.upright ? Math.min(width, overlay.height - below - 150) : width
            readonly property real thumb: 76 * k
            readonly property real banner: overlay.height * 0.38
            readonly property real floor: height - (overlay.upright ? 78 : 62) // above the corner buttons
            readonly property real start: overlay.immersive ? floor - below : (height - cover - below) / 2
            readonly property real titleTop: (overlay.immersive ? start : start + cover) + 18 * k

            width: overlay.upright ? Math.min(overlay.width * 0.84, overlay.height * 0.62, 1000) : Math.max(180, Math.min(leftPane.width * 0.66, overlay.height - 300, 460))
            height: parent.height
            anchors.horizontalCenter: parent.horizontalCenter

            Vinyl {
                id: record
                visible: overlay.look === "vinyl"
                x: player.mix((player.width - width) / 2, 0)
                y: player.mix(player.start, 78)
                width: player.mix(player.cover * 0.94, player.thumb)
                cover: overlay.currentTrack.artworkUrl || ""
                playing: overlay.isPlaying && overlay.open
                still: overlay.reducedMotion
                progress: overlay.durationMs > 0 ? overlay.positionMs / overlay.durationMs : 0
            }
            Item {
                visible: overlay.look === "cover" || (overlay.look === "immersive" && !overlay.immersive)
                x: player.mix((player.width - width) / 2, 0)
                y: player.mix(player.start, 78)
                width: player.mix(player.cover, player.thumb); height: width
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

            RowLayout {
                id: titleRow
                x: player.mix(0, overlay.immersive ? 0 : player.thumb + 16 * player.k)
                y: player.mix(player.titleTop, overlay.immersive ? player.banner - height : 78 + (player.thumb - height) / 2)
                width: parent.width - x
                spacing: 8 * player.k
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text { Layout.fillWidth: true; text: overlay.currentTrack.title || qsTr("Nothing is playing"); font.family: Theme.fontFamily; font.pixelSize: Math.round(15 * player.k); font.weight: Font.DemiBold; color: "#FFFFFF"; elide: Text.ElideRight }
                    TrackLine { Layout.fillWidth: true; track: overlay.currentTrack; pixelSize: Math.round(14 * player.k); color: Qt.rgba(1, 1, 1, 0.68) }
                }
                IconButton {
                    readonly property bool on: Theme.isFavorite(overlay.currentTrack)
                    enabled: !!overlay.currentTrack.id
                    Layout.preferredWidth: 28 * player.k; Layout.preferredHeight: 28 * player.k
                    icon: on ? "star-fill" : "star"; label: qsTr("Favorite")
                    iconSize: 15 * player.k; iconColor: "#FFFFFF"; fill: overlay.soft; hoverFill: Qt.rgba(1, 1, 1, 0.24)
                    onClicked: overlay.toggleFavorite()
                }
                IconButton {
                    enabled: !!overlay.currentTrack.id
                    Layout.preferredWidth: 28 * player.k; Layout.preferredHeight: 28 * player.k
                    icon: "more"; label: qsTr("More")
                    iconSize: 16 * player.k; iconColor: "#FFFFFF"; fill: overlay.soft; hoverFill: Qt.rgba(1, 1, 1, 0.24)
                    onClicked: function(gx, gy) { overlay.openTrackMenu(overlay.currentTrack, gx, gy) }
                }
            }

            Scrubber {
                id: progress
                y: times.y - height
                width: parent.width
                thickness: 5 * player.k
                live: false
                label: qsTr("Progress")
                value: overlay.durationMs > 0 ? overlay.positionMs / overlay.durationMs : 0
                track: Qt.rgba(1, 1, 1, 0.22); fill: Qt.rgba(1, 1, 1, 0.85)
                onMoved: function(v) { if (overlay.durationMs > 0) overlay.seekTo(v * overlay.durationMs) }
            }
            Item {
                id: times
                y: keys.y - 12 * player.k - height
                width: parent.width; height: 16 * player.k
                Text { anchors.left: parent.left; text: Theme.formatTime(overlay.durationMs * progress.shown); font: remaining.font; color: Qt.rgba(1, 1, 1, 0.55) }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    // What is heard, not what Apple could deliver: its web stream is AAC whatever the catalog says
                    text: overlay.previewing ? qsTr("Preview") : overlay.currentTrack.source === "local" ? overlay.currentTrack.qualityBadge || "" : ""
                    font: remaining.font; color: Qt.rgba(1, 1, 1, 0.55)
                }
                Text { id: remaining; anchors.right: parent.right; text: "-" + Theme.formatTime(overlay.durationMs * (1 - progress.shown)); font.family: Theme.fontFamily; font.pixelSize: Math.round(11 * player.k); font.weight: Font.Medium; font.features: ({ "tnum": 1 }); color: Qt.rgba(1, 1, 1, 0.55) }
            }

            RowLayout {
                id: keys
                y: player.mix(player.titleTop - 18 * player.k + player.below, player.floor) - height
                width: parent.width
                IconButton { Layout.preferredWidth: implicitWidth * player.k; Layout.preferredHeight: implicitHeight * player.k; icon: "shuffle"; label: qsTr("Shuffle"); iconSize: 16 * player.k; iconColor: "#FFFFFF"; fill: overlay.shuffleEnabled ? Qt.rgba(1, 1, 1, 0.28) : "transparent"; hoverFill: overlay.soft; onClicked: overlay.toggleShuffle() }
                Item { Layout.fillWidth: true }
                IconButton { Layout.preferredWidth: 46 * player.k; Layout.preferredHeight: 46 * player.k; icon: "prev"; label: qsTr("Previous"); iconSize: 28 * player.k; iconColor: "#FFFFFF"; hoverFill: overlay.soft; onClicked: overlay.previousTrack() }
                Item { Layout.preferredWidth: player.width * 0.05 }
                IconButton { Layout.preferredWidth: 54 * player.k; Layout.preferredHeight: 54 * player.k; icon: overlay.isPlaying ? "pause" : "play"; label: overlay.isPlaying ? qsTr("Pause") : qsTr("Play"); iconSize: 34 * player.k; iconColor: "#FFFFFF"; hoverFill: overlay.soft; onClicked: overlay.togglePlayPause() }
                Item { Layout.preferredWidth: player.width * 0.05 }
                IconButton { Layout.preferredWidth: 46 * player.k; Layout.preferredHeight: 46 * player.k; icon: "next"; label: qsTr("Next"); iconSize: 28 * player.k; iconColor: "#FFFFFF"; hoverFill: overlay.soft; onClicked: overlay.nextTrack() }
                Item { Layout.fillWidth: true }
                IconButton { Layout.preferredWidth: implicitWidth * player.k; Layout.preferredHeight: implicitHeight * player.k; icon: overlay.repeatMode === 2 ? "repeat-one" : "repeat"; label: qsTr("Repeat"); iconSize: 16 * player.k; iconColor: "#FFFFFF"; fill: overlay.repeatMode > 0 ? Qt.rgba(1, 1, 1, 0.28) : "transparent"; hoverFill: overlay.soft; onClicked: overlay.cycleRepeat() }
            }
        }
    }

    // ---- lyrics / queue
    Item {
        id: sidePane
        // Upright, its words start where the title and the controls start
        x: overlay.upright ? player.x - 14 : leftPane.width
        y: !overlay.upright ? 0 : overlay.immersive ? player.banner + 20 * player.k : 78 + player.thumb + 20 * player.k
        width: overlay.upright ? player.width + 28 : Math.max(0, parent.width * 0.95 - x)
        height: overlay.upright ? Math.max(0, player.floor - keys.height - times.height - progress.height - 32 * player.k - y) : parent.height
        opacity: overlay.sideVisible ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 240 } }

        LyricsView {
            // Clear of the corner buttons, so no line runs under them
            anchors { fill: parent; topMargin: overlay.upright ? 0 : 58; bottomMargin: overlay.upright ? 0 : 58 }
            visible: overlay.showLyrics
            active: overlay.open && overlay.showLyrics
            lyrics: overlay.lyricsData
            positionMs: overlay.positionMs
            isPlaying: overlay.isPlaying && overlay.audible
            hasTrack: !!overlay.currentTrack.title
            reducedMotion: overlay.reducedMotion
            timingValid: !overlay.previewing
            fontPx: Math.round(Theme.lyricsScale * Math.max(24, overlay.upright ? Math.min(52, player.width * 0.052) : Math.min(46, overlay.width * 0.030)))
            sidePadding: 14
            anchor: 0.22
            onSeekTo: function(ms) { overlay.seekTo(ms) }
        }
        QueueList {
            y: overlay.upright ? 0 : 56
            width: parent.width / scale; height: (parent.height - 2 * y) / scale
            scale: player.k; transformOrigin: Item.TopLeft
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
