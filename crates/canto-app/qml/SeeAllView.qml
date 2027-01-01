import QtQuick
import QtQuick.Layouts

// Everything behind a row's title: a grid of songs, or of albums, playlists and artists
GridView {
    id: view
    property string heading: ""
    property var page: ({ loading: true })
    property string currentTrackId: ""
    property bool isPlaying: false
    signal openItem(var item)
    signal playItem(var item)
    signal openItemMenu(var item, real gx, real gy)
    signal playTrackList(var list, int startIndex, bool shuffle)
    signal openTrackMenu(var track, real gx, real gy)

    readonly property var songs: page.tracks || []
    readonly property var items: page.items || []
    readonly property bool isSongs: songs.length > 0
    readonly property int columns: width > 1080 ? 3 : 2
    readonly property real tile: Theme.tileWidth(width, width > 1150 ? 6 : 5, 20, 140, 210)

    leftMargin: 36; rightMargin: 16
    clip: true
    model: isSongs ? songs : items
    cellWidth: isSongs ? Math.floor((width - 72) / columns) : tile + 20
    cellHeight: isSongs ? 54 : tile + 68
    cacheBuffer: 500
    boundsBehavior: Flickable.StopAtBounds
    bottomMargin: 40
    SmoothScroll { flick: view; place: view.page.key || "" }

    header: Column {
        width: view.width - 72
        topPadding: 24; bottomPadding: 22
        spacing: 22
        Text { width: parent.width; text: view.heading; font.family: Theme.fontDisplay; font.pixelSize: 32; font.weight: Font.Bold; font.letterSpacing: -0.6; color: Theme.textPrimary; elide: Text.ElideRight }
        PageSkeleton { visible: !!view.page.loading && !view.count; width: parent.width; kind: "songs" }
        Text {
            visible: !view.page.loading && !view.count
            text: view.page.failed ? qsTr("This list could not be loaded.") : qsTr("Nothing here")
            font.family: Theme.fontFamily; font.pixelSize: 15; color: Theme.textSecondary
        }
    }
    delegate: Loader {
        readonly property var entry: modelData
        readonly property int place: index
        width: view.cellWidth
        sourceComponent: view.isSongs ? song : modelData.kind === "artist" ? artist : album
    }
    Component { id: song; TrackTile { width: view.cellWidth - 20; track: parent.entry; showAlbum: true; currentTrackId: view.currentTrackId; isPlaying: view.isPlaying; onPlayed: view.playTrackList(view.songs, parent.place, false); onMenuRequested: function(gx, gy) { view.openTrackMenu(track, gx, gy) } } }
    Component { id: artist; ArtistCard { width: view.tile; artist: parent.entry; onClicked: view.openItem(artist) } }
    Component { id: album; AlbumCard { cardWidth: view.tile; albumData: parent.entry; onClicked: view.openItem(albumData); onPlayClicked: view.playItem(albumData); onMenuRequested: function(_, gx, gy) { view.openItemMenu(albumData, gx, gy) } } }
}
