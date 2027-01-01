import QtQuick
import QtQuick.Layouts

// Docked transport bar: controls left, "LCD" in the middle, volume / lyrics / queue and window buttons right.
// The LCD takes exactly the room the two sides leave, so nothing can overlap or fall off the window.
Item {
    id: topBar

    property real cornerRadius: 0
    property var currentTrack: ({})
    property bool isPlaying: false
    property real positionMs: 0
    property real durationMs: 0
    property real volume: 0.85
    property bool shuffleEnabled: false
    property int repeatMode: 0
    property string audioBadge: ""
    property bool queueOpen: false
    property bool lyricsOpen: false
    property bool isMaximized: false
    // As a capsule over the bottom of the page instead of docked to the top
    property bool floating: false
    property string sleepText: "" // while the sleep timer runs
    signal sleepRequested(real gx, real gy)
    property bool songOpen: false
    signal toggleSong()
    signal songDropped(var song)
    readonly property bool hasTrack: !!currentTrack.title
    readonly property bool previewing: audioBadge.indexOf("Preview") === 0

    signal togglePlayPause()
    signal previousTrack()
    signal nextTrack()
    signal seekTo(real ms)
    signal volumeChangedByUser(real v)
    signal toggleMute()
    signal toggleShuffle()
    signal cycleRepeat()
    signal toggleFavorite()
    signal toggleQueue()
    signal toggleLyrics()
    signal openFullPlayer()
    signal openTrackMenu(var track, real gx, real gy)
    signal windowDragRequested()
    signal windowMinimizeRequested()
    signal windowMaximizeRequested()
    signal windowCloseRequested()

    height: 54

    ShaderEffect {
        x: -28; y: -20
        width: parent.width + 56; height: parent.height + 52
        visible: topBar.floating && GraphicsInfo.api !== GraphicsInfo.Software
        property real u_radius: 27
        property real u_sigma: 9
        property real u_opacity: Theme.menuShadow
        property size u_boxSize: Qt.size(topBar.width, topBar.height)
        property size u_totalSize: Qt.size(width, height)
        fragmentShader: "qrc:/canto/shaders/soft_shadow.frag.qsb"
    }
    Loader {
        anchors.fill: parent
        active: topBar.floating
        sourceComponent: BlurPanel { backdropSource: topBar.backdrop; radius: 27; tintColor: Theme.alpha(Theme.surfaceTint, 0.90); borderColor: Theme.hairlineStrong }
    }
    property Item backdrop: null

    Rectangle {
        visible: !topBar.floating
        anchors.fill: parent
        color: Theme.winTopBar
        Behavior on color { ColorAnimation { duration: 260 } }
        topRightRadius: topBar.cornerRadius
    }
    Rectangle {
        visible: !topBar.floating
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 1
        color: Theme.hairline
    }
    MouseArea {
        anchors.fill: parent
        onPressed: if (!topBar.floating) topBar.windowDragRequested()
        onDoubleClicked: if (!topBar.floating) topBar.windowMaximizeRequested()
    }

    Row {
        id: transport
        anchors { left: parent.left; leftMargin: topBar.width < 900 ? 10 : 20; verticalCenter: parent.verticalCenter }
        spacing: topBar.width < 900 ? 0 : 4

        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            width: 30; height: 30; iconSize: 15
            icon: "shuffle"; label: qsTr("Shuffle")
            iconColor: topBar.shuffleEnabled ? Theme.iconTint : Theme.textSecondary
            onClicked: topBar.toggleShuffle()
        }
        IconButton { anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; iconSize: 20; icon: "prev"; label: qsTr("Previous"); onClicked: topBar.previousTrack() }
        IconButton { anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; iconSize: 22; icon: topBar.isPlaying ? "pause" : "play"; label: topBar.isPlaying ? qsTr("Pause") : qsTr("Play"); onClicked: topBar.togglePlayPause() }
        IconButton { anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; iconSize: 20; icon: "next"; label: qsTr("Next"); onClicked: topBar.nextTrack() }
        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            width: 30; height: 30; iconSize: 15
            icon: topBar.repeatMode === 2 ? "repeat-one" : "repeat"; label: qsTr("Repeat")
            iconColor: topBar.repeatMode > 0 ? Theme.iconTint : Theme.textSecondary
            onClicked: topBar.cycleRepeat()
        }
    }

    Row {
        id: tools
        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
        spacing: 2

        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            iconSize: 17
            icon: topBar.volume <= 0.01 ? "volume-mute" : "volume"; label: qsTr("Mute or unmute")
            onClicked: topBar.toggleMute()
            WheelHandler { onWheel: function(ev) { topBar.nudgeVolume(ev) } }
        }
        Scrubber {
            visible: topBar.width >= 760
            anchors.verticalCenter: parent.verticalCenter
            width: topBar.width >= 960 ? 90 : 64
            height: 22
            label: qsTr("Volume")
            value: topBar.volume
            fill: Theme.textSecondary
            onMoved: function(v) { topBar.volumeChangedByUser(v) }
            WheelHandler { onWheel: function(ev) { topBar.nudgeVolume(ev) } }
        }
        Item { width: 8; height: 1 }
        IconButton { visible: topBar.sleepText.length > 0; anchors.verticalCenter: parent.verticalCenter; iconSize: 16; icon: "moon"; iconColor: Theme.accent; label: topBar.sleepText; onClicked: function(gx, gy) { topBar.sleepRequested(gx, gy) } }
        ToggleButton { icon: "lyrics"; label: qsTr("Lyrics"); on: topBar.lyricsOpen; onClicked: topBar.toggleLyrics() }
        ToggleButton { visible: topBar.width >= 820; icon: "info"; label: qsTr("About This Song"); on: topBar.songOpen; onClicked: topBar.toggleSong() }
        ToggleButton { icon: "queue"; label: qsTr("Up Next"); on: topBar.queueOpen; onClicked: topBar.toggleQueue() }
        Item { width: topBar.floating ? 6 : topBar.width < 900 ? 4 : 14; height: 1 }

        CaptionButton { visible: !topBar.floating; icon: "minimize"; label: qsTr("Minimize"); onClicked: topBar.windowMinimizeRequested() }
        CaptionButton { visible: !topBar.floating; icon: topBar.isMaximized ? "restore" : "maximize"; label: qsTr("Maximize"); onClicked: topBar.windowMaximizeRequested() }
        CaptionButton { visible: !topBar.floating; icon: "close"; label: qsTr("Close"); danger: true; onClicked: topBar.windowCloseRequested() }
    }

    function nudgeVolume(ev) {
        topBar.volumeChangedByUser(Math.max(0, Math.min(1, topBar.volume + (ev.angleDelta.y > 0 ? 0.05 : -0.05))))
    }

    Rectangle {
        id: lcd
        readonly property real roomLeft: transport.x + transport.width + 14
        readonly property real roomRight: tools.x - 14
        width: Math.max(120, Math.min(560, roomRight - roomLeft))
        height: 42
        anchors.verticalCenter: parent.verticalCenter
        // Centred in the bar when it fits there, otherwise pushed by whichever side is wider
        x: Math.max(roomLeft, Math.min(roomRight - width, (topBar.width - width) / 2))
        radius: 6
        color: topBar.floating ? "transparent" : Theme.lcdBg
        border.width: 1
        border.color: topBar.floating ? "transparent" : Theme.lcdBorder

        HoverHandler { id: hover }

        Item {
            id: art
            visible: topBar.hasTrack
            x: 1; y: 1
            width: 40; height: 40
            Rectangle { anchors.fill: parent; color: Theme.bgSurface2; topLeftRadius: 5; bottomLeftRadius: 5 }
            RoundedImage { anchors.fill: parent; radius: 5; source: topBar.currentTrack.artworkUrl || "" }
            Rectangle {
                anchors.fill: parent
                topLeftRadius: 5; bottomLeftRadius: 5
                visible: artArea.containsMouse && topBar.hasTrack
                color: Qt.rgba(0, 0, 0, 0.5)
                SfIcon { anchors.centerIn: parent; width: 18; height: 18; name: "expand"; color: "#FFFFFF" }
            }
            MouseArea {
                id: artArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: topBar.openFullPlayer()
            }
        }

        SfIcon {
            visible: !topBar.hasTrack
            anchors.centerIn: parent
            width: 18; height: 18
            name: "music"
            color: Theme.textTertiary
        }

        Item {
            id: info
            visible: topBar.hasTrack
            anchors { left: art.right; right: parent.right; top: parent.top; bottom: parent.bottom; leftMargin: 8; rightMargin: 6 }

            IconButton {
                id: fav
                anchors { right: parent.right; top: parent.top; topMargin: 2 }
                width: 22; height: 22; iconSize: 13
                visible: hover.hovered || topBar.isFavorite
                icon: topBar.isFavorite ? "star-fill" : "star"; label: qsTr("Favorite")
                iconColor: topBar.isFavorite ? Theme.textPrimary : Theme.textSecondary
                onClicked: topBar.toggleFavorite()
            }
            IconButton {
                id: more
                anchors { right: fav.left; top: parent.top; topMargin: 2 }
                width: 22; height: 22; iconSize: 14
                visible: hover.hovered
                icon: "more"; label: qsTr("More")
                iconColor: Theme.textSecondary
                onClicked: function(gx, gy) { topBar.openTrackMenu(topBar.currentTrack, gx, gy) }
            }

            // Equal margins on both sides keep the text centred and clear of the buttons
            Column {
                anchors { left: parent.left; right: parent.right; leftMargin: lcd.width > 300 ? 46 : 0; rightMargin: 46 }
                y: 4
                spacing: 0
                Text {
                    width: parent.width
                    horizontalAlignment: lcd.width > 300 ? Text.AlignHCenter : Text.AlignLeft
                    text: topBar.currentTrack.title || ""
                    font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }
                TrackLine {
                    width: parent.width
                    track: topBar.currentTrack
                    prefix: topBar.previewing ? qsTr("Preview") + " · " : ""
                    pixelSize: 11
                    centered: lcd.width > 300
                }
            }

            Text {
                visible: hover.hovered && lcd.width > 300
                anchors { left: parent.left; bottom: parent.bottom; bottomMargin: 6 }
                text: Theme.formatTime(topBar.durationMs * line.shown)
                font.family: Theme.fontFamily; font.pixelSize: 10; font.features: ({ "tnum": 1 })
                color: Theme.textTertiary
            }
            Text {
                visible: hover.hovered && lcd.width > 300
                anchors { right: parent.right; bottom: parent.bottom; bottomMargin: 6 }
                text: "-" + Theme.formatTime(topBar.durationMs * (1 - line.shown))
                font.family: Theme.fontFamily; font.pixelSize: 10; font.features: ({ "tnum": 1 })
                color: Theme.textTertiary
            }
        }

        Scrubber {
            id: line
            visible: topBar.hasTrack
            anchors { left: art.right; right: parent.right; bottom: parent.bottom; rightMargin: 4; bottomMargin: -5 }
            height: 13
            grab: 1
            thickness: 2
            live: false
            label: qsTr("Progress")
            value: topBar.durationMs > 0 ? topBar.positionMs / topBar.durationMs : 0
            fill: Theme.textSecondary
            onMoved: function(v) { if (topBar.durationMs > 0) topBar.seekTo(v * topBar.durationMs) }
        }
    }
    readonly property bool isFavorite: Theme.isFavorite(currentTrack)

    DropSpot { label: qsTr("Play Next"); radius: topBar.floating ? 27 : 0; onDropped: function(song) { topBar.songDropped(song) } }
    component ToggleButton: IconButton {
        property bool on: false
        anchors.verticalCenter: parent.verticalCenter
        iconSize: 17
        radius: 7
        fill: on ? Theme.iconTint : "transparent"
        hoverFill: on ? Theme.iconTint : Theme.bgHover
        iconColor: !on ? Theme.textPrimary : Theme.page ? Theme.page.bg : "#FFFFFF"
    }
    component CaptionButton: IconButton {
        property bool danger: false
        anchors.verticalCenter: parent.verticalCenter
        width: 34; height: 30; radius: 6
        iconSize: 13
        hoverFill: danger ? "#E81123" : Theme.bgHover
        iconColor: danger && containsMouse ? "#FFFFFF" : Theme.textSecondary
    }
}
