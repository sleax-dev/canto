import QtQuick
import QtQuick.Layouts

// Home: personal recommendations when signed in, the live charts otherwise
SmoothFlickable {
    id: homeView
    property var albums: []
    property var charts: ({ topSongs: [], topAlbums: [], topPlaylists: [] })
    property var recommendations: []
    property var recentPlayed: []
    property bool appleSignedIn: false
    property string currentTrackId: ""
    property bool isPlaying: false

    signal openAlbum(var album)
    signal openPlaylist(var playlist)
    signal playAlbum(var album)
    signal playPlaylist(var playlist)
    signal playTrackList(var list, int startIndex, bool shuffle)
    signal openAppleSignIn()
    signal openStation(var station)
    signal openTrackMenu(var track, real gx, real gy)
    signal openAlbumMenu(var album, real gx, real gy)
    signal openPlaylistMenu(var playlist, real gx, real gy)

    contentHeight: col.y + col.implicitHeight + 72
    readonly property real tile: Theme.tileWidth(width, width > 1150 ? 6 : 5, 20, 140, 210)
    readonly property real pickWidth: Theme.tileWidth(width, width > 1250 ? 5 : 4, 20, 190, 260)

    function isList(item) { return item.name !== undefined }
    function open(item) { if (item.kind === "station") openStation(item); else if (isList(item)) openPlaylist(item); else openAlbum(item) }
    function play(item) { if (item.kind === "station") openStation(item); else if (isList(item)) playPlaylist(item); else playAlbum(item) }
    function menu(item, gx, gy) { if (item.kind === "station") return; if (isList(item)) openPlaylistMenu(item, gx, gy); else openAlbumMenu(item, gx, gy) }

    // A very short list (a new account) reads better as songs
    readonly property var recentShelf: recommendations.filter(function(s) { return s.id === "recent" && s.items.length > 3 })[0] || null
    // Signed in: wait for the personal page instead of flashing the charts first
    property bool gaveUp: false
    readonly property bool waiting: appleSignedIn && !recommendations.length && !gaveUp
    Timer { interval: 7000; running: homeView.waiting; onTriggered: homeView.gaveUp = true }
    readonly property var shelves: recommendations.filter(function(s) { return s.id !== "recent" && !s.hero })
    // Top picks: Apple's own hero cards first, then the first two of each shelf under that shelf's name
    readonly property var topPicks: {
        var out = [], seen = {}
        function add(label, list, max) {
            for (var i = 0, n = 0; i < (list || []).length && n < max && out.length < 12; i++) {
                if (!list[i].id || seen[list[i].id]) continue
                seen[list[i].id] = true
                out.push({ label: label, data: list[i] })
                n++
            }
        }
        recommendations.forEach(function(s) { if (s.hero) add(s.title, s.items, 6) })
        for (var round = 0; round < 2; round++) shelves.forEach(function(s) { add(s.title, s.items, 1) })
        if (!out.length && !waiting) {
            add(qsTr("Playlist"), charts.topPlaylists, 5)
            add(qsTr("Album"), charts.topAlbums, 5)
        }
        return out
    }

    ColumnLayout {
        id: col
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 24; leftMargin: 36; rightMargin: 36 }
        spacing: 30

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: qsTr("Home")
                font.family: Theme.fontDisplay; font.pixelSize: 32; font.weight: Font.Bold; font.letterSpacing: -0.6
                color: Theme.textPrimary
            }
            PillButton { visible: !homeView.appleSignedIn; text: qsTr("Sign in with Apple"); onClicked: homeView.openAppleSignIn() }
        }

        PageSkeleton { visible: !homeView.topPicks.length; Layout.fillWidth: true; kind: "home"; tile: homeView.tile; big: homeView.pickWidth }

        ColumnLayout {
            visible: homeView.topPicks.length > 0
            Layout.fillWidth: true
            spacing: 12
            SectionTitle { text: homeView.recommendations.length ? qsTr("Top Picks for You") : qsTr("Top Picks") }
            HorizontalShelf {
                Layout.fillWidth: true
                Layout.rightMargin: -36
                shelfHeight: Math.round(homeView.pickWidth * 4 / 3)
                Repeater {
                    model: homeView.topPicks
                    TopPickCard {
                        cardWidth: homeView.pickWidth
                        eyebrow: modelData.label
                        cardData: modelData.data
                        onClicked: homeView.open(modelData.data)
                        onPlayClicked: homeView.play(modelData.data)
                        onMenuRequested: function(gx, gy) { homeView.menu(modelData.data, gx, gy) }
                    }
                }
            }
        }

        ColumnLayout {
            visible: !homeView.recentShelf && homeView.recentPlayed.length > 0
            Layout.fillWidth: true
            spacing: 12
            SectionTitle { text: qsTr("Recently Played") }
            HorizontalShelf {
                Layout.fillWidth: true
                Layout.rightMargin: -36
                shelfHeight: homeView.tile + 48
                Repeater {
                    model: homeView.recentPlayed.slice(0, 14)
                    AlbumCard {
                        cardWidth: homeView.tile
                        albumData: modelData
                        onClicked: homeView.playTrackList(homeView.recentPlayed, index, false)
                        onPlayClicked: homeView.playTrackList(homeView.recentPlayed, index, false)
                        onMenuRequested: function(_, gx, gy) { homeView.openTrackMenu(modelData, gx, gy) }
                    }
                }
            }
        }

        Shelf { title: qsTr("Recently Played"); items: homeView.recentShelf ? homeView.recentShelf.items : [] }
        Repeater {
            model: homeView.shelves
            Shelf { title: modelData.title; items: modelData.items }
        }

        ColumnLayout {
            visible: !homeView.waiting && homeView.charts.topSongs.length > 0
            Layout.fillWidth: true
            spacing: 12
            SectionTitle { text: qsTr("Most Played Songs") }
            GridLayout {
                Layout.fillWidth: true
                columns: homeView.width >= 940 ? 3 : 2
                columnSpacing: 20
                rowSpacing: 0
                Repeater {
                    model: homeView.charts.topSongs.slice(0, 12)
                    TrackTile {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        track: modelData
                        currentTrackId: homeView.currentTrackId
                        isPlaying: homeView.isPlaying
                        onPlayed: homeView.playTrackList(homeView.charts.topSongs, index, false)
                        onMenuRequested: function(gx, gy) { homeView.openTrackMenu(modelData, gx, gy) }
                    }
                }
            }
        }

        Shelf { title: qsTr("Top Albums"); items: homeView.charts.topAlbums.slice(0, 14) }
        Shelf { title: qsTr("Playlists"); items: homeView.charts.topPlaylists.slice(0, 14) }
        Shelf { title: qsTr("Your Library"); items: homeView.albums.slice(0, 14) }
    }

    component Shelf: ShelfRow {
        visible: items.length > 0 && !homeView.waiting
        tile: homeView.tile
        onOpened: function(x) { homeView.open(x) }
        onPlayed: function(x) { homeView.play(x) }
        onMenuRequested: function(x, gx, gy) { homeView.menu(x, gx, gy) }
    }
}
