import QtQuick
import QtQuick.Layouts

// Search shown. Without a query the category page (EditorialView) is shown instead.
SmoothFlickable {
    id: searchView
    property var results: ({ query: "", tracks: [], albums: [], playlists: [] })
    // What is on the page. The last results stay for a moment while new ones are on their way: an answer
    // that comes at once would otherwise flash the placeholder for a few frames
    property var shown: results
    onResultsChanged: {
        if (results.searching && !(results.tracks || []).length && shown.top && shown.top.length) { patience.restart(); return }
        patience.stop()
        shown = results
    }
    Timer { id: patience; interval: 450; onTriggered: searchView.shown = searchView.results }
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

    readonly property var tracks: shown.tracks || []
    readonly property var albums: shown.albums || []
    readonly property var playlists: shown.playlists || []
    readonly property var artists: shown.artists || []
    readonly property bool empty: !artists.length && !tracks.length && !albums.length && !playlists.length
    readonly property var hits: shown.top || []
    readonly property bool more: shown.top !== undefined // Apple has answered
    signal seeAll(string key, string title)
    signal openStation(var station)
    function all(kind, title) { seeAll("search/" + kind + "/" + shown.query, qsTr("%1: “%2”").arg(title).arg(shown.query)) }
    readonly property real tile: Theme.tileWidth(width, width > 1150 ? 6 : 5, 20, 140, 210)
    readonly property bool stacked: width < 760
    contentHeight: col.y + col.implicitHeight + 72

    ColumnLayout {
        id: col
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 24; leftMargin: 36; rightMargin: 36 }
        spacing: 28

        Text {
            Layout.fillWidth: true
            text: searchView.shown.searching ? qsTr("Searching…")
                : searchView.empty ? qsTr("No results for “%1”").arg(searchView.shown.query)
                : "“" + searchView.shown.query + "”"
            font.family: Theme.fontDisplay; font.pixelSize: searchView.empty ? 22 : 32; font.weight: Font.Bold; font.letterSpacing: -0.6
            color: Theme.textPrimary
            elide: Text.ElideRight
        }

        PageSkeleton { visible: !!searchView.shown.searching && searchView.empty; Layout.fillWidth: true; kind: "search"; tile: searchView.tile }

        // Apple's own mix: the artist, the songs and the albums that fit best
        ColumnLayout {
            visible: searchView.hits.length > 0
            Layout.fillWidth: true
            spacing: 12
            SectionTitle { text: qsTr("Top Results") }
            GridLayout {
                Layout.fillWidth: true
                columns: searchView.stacked ? 2 : 3
                columnSpacing: 14; rowSpacing: 14
                Repeater {
                    model: searchView.hits
                    Rectangle {
                        id: hit
                        readonly property bool song: modelData.kind === "song"
                        readonly property bool person: modelData.kind === "artist"
                        readonly property bool playing: song && modelData.id === searchView.currentTrackId
                        function run() {
                            if (song) searchView.playTrackList([modelData], 0, false)
                            else if (modelData.kind === "album") searchView.playAlbum(modelData)
                            else if (modelData.kind === "playlist") searchView.playPlaylist(modelData)
                        }
                        Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: 84
                        radius: 10
                        color: hitArea.containsMouse || hitPlay.containsMouse ? Theme.bgSurface2 : Theme.bgSurface1
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.title || modelData.name
                        Item {
                            id: hitArt
                            x: 10; y: 10; width: 64; height: 64
                            Rectangle { anchors.fill: parent; radius: hit.person ? 32 : 6; color: Theme.bgSurface2 }
                            RoundedImage { anchors.fill: parent; radius: hit.person ? 32 : 6; source: modelData.artworkUrl || "" }
                            IconButton {
                                id: hitPlay
                                visible: !hit.person && modelData.kind !== "station" && (hitArea.containsMouse || containsMouse || hit.playing)
                                anchors.centerIn: parent; width: 34; height: 34; iconSize: 16
                                icon: hit.playing && searchView.isPlaying ? "pause" : "play"; label: qsTr("Play")
                                iconColor: "#FFFFFF"; fill: Qt.rgba(0, 0, 0, 0.5); hoverFill: Qt.rgba(0, 0, 0, 0.7)
                                onClicked: hit.run()
                            }
                        }
                        Column {
                            anchors { left: hitArt.right; right: parent.right; leftMargin: 12; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            spacing: 3
                            Row {
                                width: parent.width; spacing: 5
                                Text { width: Math.min(implicitWidth, parent.width - (modelData.isExplicit ? 18 : 0)); text: modelData.title || modelData.name || ""; font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold; color: Theme.textPrimary; elide: Text.ElideRight }
                                ExplicitBadge { visible: !!modelData.isExplicit; anchors.verticalCenter: parent.verticalCenter }
                            }
                            Text {
                                width: parent.width
                                text: ({ song: qsTr("Song"), album: qsTr("Album"), playlist: qsTr("Playlist"), artist: qsTr("Artist"), station: qsTr("Station") })[modelData.kind] + (modelData.artist ? " · " + modelData.artist : "")
                                font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; elide: Text.ElideRight
                            }
                        }
                        MouseArea {
                            id: hitArea
                            anchors.fill: parent; z: -1
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: function(m) {
                                var p = mapToItem(null, m.x, m.y), right = m.button === Qt.RightButton
                                if (hit.song) { if (right) searchView.openTrackMenu(modelData, p.x, p.y); else hit.run() }
                                else if (modelData.kind === "album") { if (right) searchView.openAlbumMenu(modelData, p.x, p.y); else searchView.openAlbum(modelData) }
                                else if (modelData.kind === "playlist") { if (right) searchView.openPlaylistMenu(modelData, p.x, p.y); else searchView.openPlaylist(modelData) }
                                else if (hit.person && !right) Nav.artistRequested({ artistId: modelData.id })
                                else if (!right) searchView.openStation(modelData)
                            }
                        }
                    }
                }
            }
        }

        ColumnLayout {
            visible: searchView.tracks.length > 0
            Layout.fillWidth: true
            spacing: 8
            SectionTitle { text: qsTr("Songs"); link: searchView.more; onClicked: searchView.all("songs", text) }
            GridLayout {
                Layout.fillWidth: true
                columns: searchView.width > 1080 ? 3 : 2
                columnSpacing: 20
                rowSpacing: 0
                Repeater {
                    model: searchView.tracks.slice(0, searchView.width > 1080 ? 9 : 8)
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

        ColumnLayout {
            visible: searchView.artists.length > 0
            Layout.fillWidth: true
            spacing: 12
            SectionTitle { text: qsTr("Artists"); link: searchView.more; onClicked: searchView.all("artists", text) }
            HorizontalShelf {
                id: people
                Layout.fillWidth: true
                Layout.rightMargin: -36
                shelfHeight: searchView.tile + 34
                Repeater { model: searchView.artists; ShelfSlot { host: people; column: index; cell: searchView.tile; sourceComponent: ArtistCard { artist: modelData; onClicked: Nav.artistRequested({ artistId: modelData.id }) } } }
            }
        }
        ResultShelf {
            title: qsTr("Albums"); items: searchView.albums; kind: "albums"
            onOpened: function(x) { searchView.openAlbum(x) }
            onPlayed: function(x) { searchView.playAlbum(x) }
            onMenu: function(x, gx, gy) { searchView.openAlbumMenu(x, gx, gy) }
        }
        ResultShelf {
            title: qsTr("Playlists"); items: searchView.playlists; kind: "playlists"
            onOpened: function(x) { searchView.openPlaylist(x) }
            onPlayed: function(x) { searchView.playPlaylist(x) }
            onMenu: function(x, gx, gy) { searchView.openPlaylistMenu(x, gx, gy) }
        }
    }

    component ResultShelf: ColumnLayout {
        id: shelf
        property string title: ""
        property var items: []
        property string kind: ""
        signal opened(var x)
        signal played(var x)
        signal menu(var x, real gx, real gy)
        visible: items.length > 0
        Layout.fillWidth: true
        spacing: 12
        SectionTitle { text: shelf.title; link: searchView.more; onClicked: searchView.all(shelf.kind, shelf.title) }
        HorizontalShelf {
            id: found
            Layout.fillWidth: true
            Layout.rightMargin: -36
            shelfHeight: searchView.tile + 48
            Repeater {
                model: shelf.items
                ShelfSlot {
                    host: found
                    column: index
                    cell: searchView.tile
                    sourceComponent: AlbumCard {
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
}
