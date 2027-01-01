import QtQuick
import Qt.labs.platform as Platform

// Canto in the system tray, so music goes on after the window is closed
Platform.SystemTrayIcon {
    id: tray
    property string song: ""
    property string artist: ""
    property bool isPlaying: false
    property bool windowShown: true
    signal showRequested()
    signal hideRequested()
    signal togglePlayPause()
    signal nextTrack()
    signal previousTrack()
    signal quitRequested()

    icon.name: "canto"
    icon.source: "qrc:/canto/icons/tray.svg"
    icon.mask: true
    tooltip: song ? song + (artist ? " — " + artist : "") : "Canto"
    onActivated: function(reason) {
        if (reason === Platform.SystemTrayIcon.MiddleClick) togglePlayPause()
        else if (reason !== Platform.SystemTrayIcon.Context) { if (windowShown) hideRequested(); else showRequested() }
    }
    menu: Platform.Menu {
        Platform.MenuItem { visible: tray.song.length > 0; enabled: false; text: tray.song }
        Platform.MenuSeparator { visible: tray.song.length > 0 }
        Platform.MenuItem { text: tray.isPlaying ? qsTr("Pause") : qsTr("Play"); onTriggered: tray.togglePlayPause() }
        Platform.MenuItem { text: qsTr("Next"); onTriggered: tray.nextTrack() }
        Platform.MenuItem { text: qsTr("Previous"); onTriggered: tray.previousTrack() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: tray.windowShown ? qsTr("Hide Canto") : qsTr("Show Canto"); onTriggered: tray.windowShown ? tray.hideRequested() : tray.showRequested() }
        Platform.MenuItem { text: qsTr("Quit Canto"); onTriggered: tray.quitRequested() }
    }
}
