import QtQuick
import QtQuick.Layouts

Item {
    id: albView
    property bool localOnly: false
    property bool byTitle: false
    readonly property real tile: Theme.tileWidth(width, width > 1150 ? 6 : 5, 20, 140, 210)
    property var albums: []

    signal openAlbum(var album)
    signal playAlbum(var album)
    signal openAlbumMenu(var album, real gx, real gy)
    signal openFolderPicker()
    signal addFiles()

    property string order: ""
    onLocalOnlyChanged: order = ""
    onByTitleChanged: order = ""
    property var filteredAlbums: {
        if (order) return albums.filter(function(a) { return !localOnly || a.source === "local" }).sort(order === "year" ? function(a, b) { return b.year - a.year } : function(a, b) { return String(a[albView.order]).localeCompare(String(b[albView.order])) })
        if (localOnly) return albums.filter(function(a) { return a.source === "local" })
        if (byTitle) return albums.slice().sort(function(a, b) { return a.title.localeCompare(b.title) })
        return albums
    }

    // Only the cards on screen exist; building a whole library at once froze the window
    GridView {
        id: grid
        anchors { fill: parent; leftMargin: 36; rightMargin: 16 }
        clip: true
        model: albView.filteredAlbums
        cellWidth: albView.tile + 20
        cellHeight: albView.tile + 68
        cacheBuffer: 500
        reuseItems: true
        boundsBehavior: Flickable.StopAtBounds
        bottomMargin: 76
        SmoothScroll { flick: grid; place: albView.localOnly ? "local" : albView.byTitle ? "albums" : "recent" }
        header: ColumnLayout {
            width: grid.width - 20
            spacing: 22
            Item { Layout.preferredHeight: 2 }
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: albView.localOnly ? qsTr("Local Music") : albView.byTitle ? qsTr("Albums") : qsTr("Recently Added")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 32
                    font.weight: Font.Bold
                    font.letterSpacing: -0.6
                    color: Theme.textPrimary
                }
                Item { Layout.fillWidth: true }
                Picker { visible: albView.byTitle || albView.localOnly; options: (albView.byTitle ? [["", qsTr("Title")]] : [["", qsTr("Newest first")], ["title", qsTr("Title")]]).concat([["artist", qsTr("Artist")], ["year", qsTr("Year")]]); value: albView.order; onPicked: function(v) { albView.order = v } }
                PillButton { visible: albView.localOnly; text: qsTr("Add Files"); icon: "import"; fill: Theme.bgSurface1; textColor: Theme.textPrimary; onClicked: albView.addFiles() }
                PillButton { visible: albView.localOnly; text: qsTr("Add Folder"); icon: "plus"; fill: Theme.bgSurface1; textColor: Theme.textPrimary; onClicked: albView.openFolderPicker() }
            }

            // Empty state
            Rectangle {
                visible: albView.filteredAlbums.length === 0
                Layout.fillWidth: true
                Layout.preferredHeight: 220
                radius: 16
                color: Theme.bgSurface1
                border.width: 1
                border.color: Theme.hairline

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 10
                    SfIcon { Layout.alignment: Qt.AlignHCenter; width: 36; height: 36; name: "albums"; color: Theme.textTertiary }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: qsTr("No albums yet")
                        font.family: Theme.fontFamily
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                        color: Theme.textPrimary
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: qsTr("Add a folder with FLAC, ALAC or MP3 files, or sign in with your Apple Account.")
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        color: Theme.textSecondary
                    }
                    PillButton { Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 6; text: qsTr("Choose Music Folder"); onClicked: albView.openFolderPicker() }
                }
            }
            Item { Layout.preferredHeight: 1 }
        }
        delegate: AlbumCard {
            albumData: modelData
            cardWidth: albView.tile
            onClicked: function(a) { albView.openAlbum(a) }
            onPlayClicked: function(a) { albView.playAlbum(a) }
            onMenuRequested: function(a, gx, gy) { albView.openAlbumMenu(a, gx, gy) }
        }
    }
}
