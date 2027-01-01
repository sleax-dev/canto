import QtQuick
import QtQuick.Layouts

// Search results. Without a query the category page (EditorialView) is shown instead.
SmoothFlickable {
    id: searchView
    property var results: ({ query: "", tracks: [], albums: [], playlists: [] })
    property string currentTrackId: ""
    property bool isPlaying: false
    signal playTrackList(var list, int startIndex, bool shuffle)
    signal openAlbum(var album)
    signal openPlaylist(var playlist)
    signal playAlbum(var album)
    signal playPlaylist(var playlist)
    signal openTrackMenu(var track, real gx, real gy)
    signal openAlbumMenu(var album, real gx, real gy)
    signal openPlaylistMenu(var playlist, real gx, real gy)

    readonly property var tracks: results.tracks || []
    readonly property var albums: results.albums || []
    readonly property var playlists: results.playlists || []
    readonly property var artists: results.artists || []
    readonly property bool empty: !artists.length && !tracks.length && !albums.length && !playlists.length
    readonly property var best: tracks.length ? tracks[0] : null
    readonly property real tile: Theme.tileWidth(width, width > 1150 ? 6 : 5, 20, 140, 210)
    readonly property bool stacked: width < 760
    contentHeight: col.y + col.implicitHeight + 72

    ColumnLayout {
        id: col
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 24; leftMargin: 36; rightMargin: 36 }
        spacing: 28

        Text {
            Layout.fillWidth: true
            text: searchView.results.searching ? qsTr("Searching…")
                : searchView.empty ? qsTr("No results for “%1”").arg(searchView.results.query)
                : "“" + searchView.results.query + "”"
            font.family: Theme.fontDisplay; font.pixelSize: searchView.empty ? 22 : 32; font.weight: Font.Bold; font.letterSpacing: -0.6
            color: Theme.textPrimary
            elide: Text.ElideRight
        }

        PageSkeleton { visible: !!searchView.results.searching && searchView.empty; Layout.fillWidth: true; kind: "search"; tile: searchView.tile }

        GridLayout {
            visible: searchView.best !== null
            Layout.fillWidth: true
            columns: searchView.stacked ? 1 : 2
            columnSpacing: 28
            rowSpacing: 22

            ColumnLayout {
                Layout.preferredWidth: 290
                Layout.maximumWidth: searchView.stacked ? Number.POSITIVE_INFINITY : 290
                Layout.fillWidth: searchView.stacked
                Layout.alignment: Qt.AlignTop
                spacing: 12
                SectionTitle { text: qsTr("Top Result") }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 216
                    radius: 14
                    color: topArea.containsMouse || topPlay.containsMouse ? Theme.bgSurface2 : Theme.bgSurface1
                    border.width: 1; border.color: Theme.hairline

                    Item {
                        id: topArt
                        x: 18; y: 18; width: 96; height: 96
                        Rectangle { anchors.fill: parent; radius: 8; color: Theme.bgSurface2 }
                        RoundedImage { anchors.fill: parent; radius: 8; source: searchView.best ? searchView.best.artworkUrl : "" }
                    }
                    IconButton {
                        id: topPlay
                        anchors { right: parent.right; bottom: parent.bottom; margins: 16 }
                        width: 42; height: 42
                        icon: "play"; iconSize: 20; label: qsTr("Play")
                        iconColor: Theme.solidButtonText; fill: Theme.solidButton; hoverFill: Theme.alpha(Theme.solidButton, 0.86)
                        onClicked: searchView.playTrackList(searchView.tracks, 0, false)
                    }
                    // Ends where the play button starts, however long the title is
                    Column {
                        anchors { left: parent.left; right: topPlay.left; bottom: parent.bottom; leftMargin: 18; rightMargin: 12; bottomMargin: 18 }
                        spacing: 3
                        Text { width: parent.width; text: searchView.best ? searchView.best.title : ""; font.family: Theme.fontDisplay; font.pixelSize: 18; font.weight: Font.Bold; color: Theme.textPrimary; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                        TrackLine { width: parent.width; track: searchView.best || ({}); prefix: qsTr("Song") + " · "; showAlbum: false; pixelSize: 13 }
                    }
                    MouseArea {
                        id: topArea
                        anchors.fill: parent; z: -1
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(m) {
                            if (m.button === Qt.RightButton) { var p = mapToItem(null, m.x, m.y); searchView.openTrackMenu(searchView.best, p.x, p.y) }
                            else searchView.playTrackList(searchView.tracks, 0, false)
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 8
                SectionTitle { text: qsTr("Songs") }
                GridLayout {
                    Layout.fillWidth: true
                    columns: searchView.width > 1080 ? 2 : 1
                    columnSpacing: 20
                    rowSpacing: 0
                    Repeater {
                        model: searchView.tracks.slice(0, searchView.width > 1080 ? 8 : 6)
                        TrackTile {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            track: modelData
                            showAlbum: true
                            currentTrackId: searchView.currentTrackId
                            isPlaying: searchView.isPlaying
                            onPlayed: searchView.playTrackList(searchView.tracks, index, false)
                            onMenuRequested: function(gx, gy) { searchView.openTrackMenu(modelData, gx, gy) }
                        }
                    }
                }
            }
        }

        ColumnLayout {
            visible: searchView.artists.length > 0
            Layout.fillWidth: true
            spacing: 12
            SectionTitle { text: qsTr("Artists") }
            HorizontalShelf {
                Layout.fillWidth: true
                Layout.rightMargin: -36
                shelfHeight: searchView.tile + 34
                Repeater { model: searchView.artists; ArtistCard { width: searchView.tile; artist: modelData; onClicked: Nav.artistRequested({ artistId: modelData.id }) } }
            }
        }
        ResultShelf {
            title: qsTr("Albums"); items: searchView.albums
            onOpened: function(x) { searchView.openAlbum(x) }
            onPlayed: function(x) { searchView.playAlbum(x) }
            onMenu: function(x, gx, gy) { searchView.openAlbumMenu(x, gx, gy) }
        }
        ResultShelf {
            title: qsTr("Playlists"); items: searchView.playlists
            onOpened: function(x) { searchView.openPlaylist(x) }
            onPlayed: function(x) { searchView.playPlaylist(x) }
            onMenu: function(x, gx, gy) { searchView.openPlaylistMenu(x, gx, gy) }
        }
    }

    component ResultShelf: ColumnLayout {
        id: shelf
        property string title: ""
        property var items: []
        signal opened(var x)
        signal played(var x)
        signal menu(var x, real gx, real gy)
        visible: items.length > 0
        Layout.fillWidth: true
        spacing: 12
        SectionTitle { text: shelf.title }
        HorizontalShelf {
            Layout.fillWidth: true
            Layout.rightMargin: -36
            shelfHeight: searchView.tile + 48
            Repeater {
                model: shelf.items
                AlbumCard {
                    cardWidth: searchView.tile
                    albumData: modelData
                    onClicked: shelf.opened(modelData)
                    onPlayClicked: shelf.played(modelData)
                    onMenuRequested: function(_, gx, gy) { shelf.menu(modelData, gx, gy) }
                }
            }
        }
    }
}
