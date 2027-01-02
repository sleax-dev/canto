import QtQuick
import QtQuick.Effects
import QtQuick.Window

// Always-on-top cover with the controls on a blurred lower part
Window {
    id: miniWin
    width: 320
    height: 320
    minimumWidth: 260
    minimumHeight: 260
    maximumWidth: 399
    maximumHeight: 399
    visible: false
    title: qsTr("Mini Player")
    flags: Qt.Window | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "transparent"

    property var currentTrack: ({})
    property bool isPlaying: false
    property real positionMs: 0
    property real durationMs: 0
    property bool shuffleEnabled: false
    property int repeatMode: 0
    property bool record: false // as in the full player
    property bool reducedMotion: false
    readonly property real grey: Theme.greyness(currentTrack.palette)
    readonly property color own: currentTrack.palette && currentTrack.palette.length ? Qt.darker(currentTrack.palette[0], 1.5) : "#2A2A2E"
    readonly property color base: grey > 0 ? Qt.tint(own, Theme.alpha(Qt.hsva(Theme.toneHue, 0.72, 0.34, 1), grey)) : own

    signal togglePlayPause()
    signal previousTrack()
    signal nextTrack()
    signal seekTo(real ms)
    signal toggleFavorite()
    signal toggleShuffle()
    signal cycleRepeat()
    signal openFullPlayer()

    Item {
        id: scene
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect { maskEnabled: true; maskSource: shape; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }

        Rectangle { anchors.fill: parent; color: miniWin.base }
        Image { id: cover; anchors.fill: parent; source: miniWin.currentTrack.artworkUrl || ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
        SfIcon { anchors.centerIn: parent; visible: cover.status !== Image.Ready; width: 64; height: 64; name: "music"; color: Qt.rgba(1, 1, 1, 0.3) }

        MultiEffect { anchors.fill: parent; visible: miniWin.record && cover.status === Image.Ready; source: cover; autoPaddingEnabled: false; blurEnabled: true; blur: 1.0; blurMax: 64; brightness: -0.12; colorization: miniWin.grey * 0.72; colorizationColor: Theme.tone }
        Vinyl {
            visible: miniWin.record
            width: Math.round(miniWin.height * 0.50)
            x: (miniWin.width - width) / 2 - width * 0.03; y: 16
            cover: miniWin.currentTrack.artworkUrl || ""
            playing: miniWin.isPlaying && miniWin.visible
            still: miniWin.reducedMotion
            progress: miniWin.durationMs > 0 ? miniWin.positionMs / miniWin.durationMs : 0
        }
        // The lower part of the cover, blurred, fading in from the top
        MultiEffect {
            anchors.fill: parent
            visible: cover.status === Image.Ready && !miniWin.record
            source: cover
            autoPaddingEnabled: false
            blurEnabled: true; blur: 1.0; blurMax: 48
            colorization: miniWin.grey * 0.72; colorizationColor: Theme.tone
            maskEnabled: true; maskSource: lower; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: parent.height * 0.62
            gradient: Gradient { GradientStop { position: 0; color: Theme.alpha(miniWin.base, 0) } GradientStop { position: 0.55; color: Theme.alpha(miniWin.base, 0.72) } GradientStop { position: 1; color: Theme.alpha(miniWin.base, 0.9) } }
        }
        MouseArea { id: whole; anchors.fill: parent; hoverEnabled: true; onPressed: miniWin.startSystemMove() }

        Row {
            anchors { left: parent.left; top: parent.top; margins: 10 }
            spacing: 6
            opacity: hover.hovered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Round { icon: "close"; label: qsTr("Close"); iconSize: 12; onClicked: miniWin.visible = false }
            Round { icon: "expand"; label: qsTr("Full player"); iconSize: 14; onClicked: miniWin.openFullPlayer() }
        }

        Column {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 16; rightMargin: 16; bottomMargin: 12 }
            spacing: 4
            Item {
                width: parent.width; height: 36
                Column {
                    anchors { left: parent.left; right: star.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    Text { width: parent.width; text: miniWin.currentTrack.title || qsTr("Nothing is playing"); font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold; color: "#FFFFFF"; elide: Text.ElideRight }
                    Text { width: parent.width; text: miniWin.currentTrack.artist || ""; font.family: Theme.fontFamily; font.pixelSize: 13; color: Qt.rgba(1, 1, 1, 0.72); elide: Text.ElideRight }
                }
                Round {
                    id: star
                    readonly property bool on: Theme.isFavorite(miniWin.currentTrack)
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    enabled: !!miniWin.currentTrack.id
                    icon: on ? "star-fill" : "star"; label: qsTr("Favorite"); iconSize: 14
                    onClicked: miniWin.toggleFavorite()
                }
            }
            Scrubber {
                id: bar
                width: parent.width
                live: false
                label: qsTr("Progress")
                value: miniWin.durationMs > 0 ? miniWin.positionMs / miniWin.durationMs : 0
                track: Qt.rgba(1, 1, 1, 0.26); fill: Qt.rgba(1, 1, 1, 0.9)
                onMoved: function(v) { if (miniWin.durationMs > 0) miniWin.seekTo(v * miniWin.durationMs) }
            }
            Item {
                width: parent.width; height: 12
                Text { anchors.left: parent.left; text: Theme.formatTime(miniWin.durationMs * bar.shown); font: left.font; color: Qt.rgba(1, 1, 1, 0.6) }
                Text { id: left; anchors.right: parent.right; text: "-" + Theme.formatTime(miniWin.durationMs * (1 - bar.shown)); font.family: Theme.fontFamily; font.pixelSize: 10; font.features: ({ "tnum": 1 }); color: Qt.rgba(1, 1, 1, 0.6) }
            }
            Item {
                width: parent.width; height: 40
                Round { anchors { left: parent.left; verticalCenter: parent.verticalCenter } fill: miniWin.shuffleEnabled ? Qt.rgba(1, 1, 1, 0.28) : "transparent"; icon: "shuffle"; label: qsTr("Shuffle"); iconSize: 15; onClicked: miniWin.toggleShuffle() }
                Row {
                    anchors.centerIn: parent
                    spacing: 14
                    Round { width: 38; height: 38; fill: "transparent"; icon: "prev"; label: qsTr("Previous"); iconSize: 24; onClicked: miniWin.previousTrack() }
                    Round { width: 40; height: 40; fill: "transparent"; icon: miniWin.isPlaying ? "pause" : "play"; label: miniWin.isPlaying ? qsTr("Pause") : qsTr("Play"); iconSize: 28; onClicked: miniWin.togglePlayPause() }
                    Round { width: 38; height: 38; fill: "transparent"; icon: "next"; label: qsTr("Next"); iconSize: 24; onClicked: miniWin.nextTrack() }
                }
                Round { anchors { right: parent.right; verticalCenter: parent.verticalCenter } fill: miniWin.repeatMode > 0 ? Qt.rgba(1, 1, 1, 0.28) : "transparent"; icon: miniWin.repeatMode === 2 ? "repeat-one" : "repeat"; label: qsTr("Repeat"); iconSize: 15; onClicked: miniWin.cycleRepeat() }
            }
        }
        HoverHandler { id: hover }
    }

    Item { id: shape; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 18 } }
    Item {
        id: lower; anchors.fill: parent; visible: false; layer.enabled: true
        Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0.42; color: "transparent" } GradientStop { position: 0.62; color: "#FFFFFF" } } }
    }

    component Round: IconButton {
        width: 28; height: 28
        iconColor: "#FFFFFF"
        fill: Qt.rgba(0, 0, 0, 0.34)
        hoverFill: Qt.rgba(1, 1, 1, 0.22)
    }
}
