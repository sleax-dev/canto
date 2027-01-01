import QtQuick
import QtQuick.Layouts

// A titled sideways row of albums, playlists, stations and artists, as Apple groups them
ColumnLayout {
    id: shelf
    property string title: ""
    property var items: []
    property real tile: 180
    property bool link: false
    signal titleClicked()
    signal opened(var item)
    signal played(var item)
    signal menuRequested(var item, real gx, real gy)

    visible: items.length > 0
    Layout.fillWidth: true
    spacing: 12
    SectionTitle { text: shelf.title; link: shelf.link; onClicked: shelf.titleClicked() }
    HorizontalShelf {
        Layout.fillWidth: true
        Layout.rightMargin: -36
        shelfHeight: shelf.tile + 48
        Repeater {
            model: shelf.items
            Loader {
                readonly property var entry: modelData
                sourceComponent: modelData.kind === "artist" ? artistCard : albumCard
            }
        }
    }
    Component { id: artistCard; ArtistCard { width: shelf.tile; artist: parent.entry; onClicked: shelf.opened(artist) } }
    Component {
        id: albumCard
        AlbumCard {
            cardWidth: shelf.tile
            albumData: parent.entry
            onClicked: shelf.opened(albumData)
            onPlayClicked: shelf.played(albumData)
            onMenuRequested: function(_, gx, gy) { shelf.menuRequested(albumData, gx, gy) }
        }
    }
}
