import QtQuick
import QtQuick.Layouts

// About the playing song, beside the page: cover, who made it, what comes next
SmoothFlickable {
    id: panel
    property var track: ({})
    property var next: null
    property var credits: ({})
    property bool signedIn: false
    signal creditsRequested(string songId)
    signal radioRequested(var track)
    signal favoriteRequested()
    signal menuRequested(real gx, real gy)
    signal nextClicked()

    readonly property string song: track.source !== "local" && track.appleId ? track.appleId : ""
    readonly property var groups: credits.id === song ? credits.groups || [] : []
    function ask() { if (visible && song && credits.id !== song) creditsRequested(song) }
    onSongChanged: { contentY = 0; ask() }
    onVisibleChanged: ask()
    contentHeight: col.implicitHeight + 48

    ColumnLayout {
        id: col
        x: 18; y: 18
        width: panel.width - 36
        spacing: 18
        Item {
            Layout.fillWidth: true; Layout.preferredHeight: width
            Rectangle { anchors.fill: parent; radius: 10; color: Theme.bgSurface2; SfIcon { anchors.centerIn: parent; width: 48; height: 48; name: "music"; color: Theme.textTertiary } }
            RoundedImage { anchors.fill: parent; radius: 10; source: panel.track.artworkUrl || "" }
            MouseArea { anchors.fill: parent; enabled: !!panel.track.artworkUrl; cursorShape: Qt.PointingHandCursor; onClicked: Nav.coverRequested(panel.track.artworkUrl, panel.track.album || panel.track.title) }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text { Layout.fillWidth: true; text: panel.track.title || qsTr("Nothing is playing"); font.family: Theme.fontDisplay; font.pixelSize: 19; font.weight: Font.Bold; color: Theme.textPrimary; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                TrackLine { Layout.fillWidth: true; track: panel.track; pixelSize: 13; color: Theme.textSecondary }
            }
            IconButton { visible: !!panel.track.id; readonly property bool on: Theme.isFavorite(panel.track); implicitWidth: 30; implicitHeight: 30; icon: on ? "star-fill" : "star"; iconSize: 15; label: qsTr("Favorite"); onClicked: panel.favoriteRequested() }
            IconButton { visible: !!panel.track.id; implicitWidth: 30; implicitHeight: 30; icon: "more"; iconSize: 16; label: qsTr("More"); onClicked: function(gx, gy) { panel.menuRequested(gx, gy) } }
        }
        PillButton { visible: panel.song.length > 0 && panel.signedIn; Layout.fillWidth: true; plain: true; icon: "radio"; text: qsTr("Start Radio"); onClicked: panel.radioRequested(panel.track) }

        Card {
            visible: panel.next !== null
            title: qsTr("Up Next")
            Item {
                width: parent.width; height: 44
                RoundedImage { id: nextArt; width: 44; height: 44; radius: 5; source: panel.next ? panel.next.artworkUrl : "" }
                Column {
                    anchors { left: nextArt.right; right: parent.right; leftMargin: 11; verticalCenter: parent.verticalCenter }
                    Text { width: parent.width; text: panel.next ? panel.next.title : ""; font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary; elide: Text.ElideRight }
                    Text { width: parent.width; text: panel.next ? panel.next.artist : ""; font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; elide: Text.ElideRight }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.nextClicked() }
            }
        }
        Card {
            visible: panel.groups.length > 0
            title: qsTr("Credits")
            Repeater {
                model: panel.groups
                Column {
                    width: parent.width
                    spacing: 8
                    Text { text: modelData.title; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.textTertiary }
                    Repeater {
                        model: modelData.people.slice(0, 6)
                        Column {
                            width: parent.width
                            Text { width: parent.width; text: modelData.name; font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary; elide: Text.ElideRight }
                            Text { width: parent.width; text: modelData.roles; font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary; elide: Text.ElideRight }
                        }
                    }
                }
            }
        }
    }
    component Card: Rectangle {
        property string title: ""
        default property alias rows: inner.data
        Layout.fillWidth: true
        Layout.preferredHeight: inner.implicitHeight + 46
        radius: 12
        color: Theme.bgSurface1
        border.width: 1; border.color: Theme.hairline
        Text { x: 14; y: 12; text: parent.title; font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Bold; color: Theme.textPrimary }
        Column { id: inner; x: 14; y: 36; width: parent.width - 28; spacing: 14 }
    }
}
