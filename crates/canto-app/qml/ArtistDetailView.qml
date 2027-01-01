import QtQuick
import QtQuick.Layouts

SmoothFlickable {
    id: artistView
    property var detail: ({ loading: false, artist: ({}) })
    property string currentTrackId: ""
    property bool isPlaying: false
    readonly property var artist: detail.artist || ({})
    readonly property var topSongs: artist.topSongs || []
    readonly property var albums: artist.albums || []
    readonly property var pal: artist.palette && artist.palette.length >= 3 ? artist.palette : ["#3A3A3F", "#FFFFFF", "#FFFFFF"]
    readonly property var tint: Theme.pageTint(pal)
    // The portrait's color fills the page and the window, as in the iOS 27 design
    readonly property var pageColor: artist.name && artist.artworkUrl ? tint : null
    property var shelves: []
    property real bottomRightRadius: 0
    signal openItem(var item)
    signal seeAll(string key, string title)
    signal playItem(var item)
    signal startRadio()
    signal openItemMenu(var item, real gx, real gy)
    onVisibleChanged: if (visible) paper.enter()
    PagePaper { id: paper; parent: artistView; tint: artistView.pageColor; bottomRightRadius: artistView.bottomRightRadius }
    readonly property real tile: Theme.tileWidth(width, width > 1150 ? 6 : 5, 20, 140, 210)

    signal openAlbum(var album)
    signal playAlbum(var album)
    signal playTrackList(var list, int startIndex, bool shuffle)
    signal openTrackMenu(var track, real gx, real gy)
    signal openAlbumMenu(var album, real gx, real gy)

    contentHeight: col.y + col.implicitHeight + 72

    // The picture fills the top and melts into the page color, with the name on that seam
    Item {
        id: hero
        readonly property bool failed: !artistView.artist.name && !artistView.detail.loading
        width: parent.width
        height: failed ? 0 : Math.round(Math.max(300, Math.min(560, width * 0.46)))
        clip: true
        Image {
            id: portrait
            // Moves slower than the page, which gives the picture depth
            y: Math.max(0, artistView.contentY * 0.35)
            width: parent.width; height: parent.height
            source: artistView.artist.heroUrl || artistView.artist.artworkUrl || ""
            sourceSize.width: 1800
            fillMode: Image.PreserveAspectCrop
            // Faces are at the top of a portrait. Artists without one have their cover here, best seen in the middle
            verticalAlignment: /\/thumb\/Music/.test(source) ? Image.AlignVCenter : Image.AlignTop
            asynchronous: true
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.alpha(hero.base, 0.10) }
                GradientStop { position: 0.45; color: Theme.alpha(hero.base, 0.14) }
                GradientStop { position: 0.82; color: Theme.alpha(hero.base, 0.82) }
                GradientStop { position: 1; color: hero.base }
            }
        }
        readonly property color base: artistView.pageColor ? artistView.pageColor.bg : Theme.bgCanvas
        Column {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 }
            spacing: 14
            Rectangle { visible: !!artistView.detail.loading; anchors.horizontalCenter: parent.horizontalCenter; width: 300; height: 42; radius: 10; color: Theme.bgSurface2 }
            Text {
                visible: text.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, hero.width - 72)
                text: artistView.artist.name || ""
                font.family: Theme.fontDisplay; font.pixelSize: 46; font.weight: Font.Bold; font.letterSpacing: -1
                color: artistView.tint.fg
                elide: Text.ElideRight
            }
            Row {
                visible: artistView.topSongs.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 14
                IconButton { anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; icon: "shuffle"; iconSize: 17; label: qsTr("Shuffle play"); iconColor: artistView.tint.fg; fill: Theme.alpha(artistView.tint.fg, 0.14); hoverFill: Theme.alpha(artistView.tint.fg, 0.24); onClicked: artistView.playTrackList(artistView.topSongs, Math.floor(Math.random() * artistView.topSongs.length), true) }
                IconButton { width: 58; height: 58; icon: "play"; iconSize: 26; label: qsTr("Play artist"); iconColor: artistView.tint.bg; fill: artistView.tint.fg; hoverFill: Theme.alpha(artistView.tint.fg, 0.86); onClicked: artistView.playTrackList(artistView.topSongs, 0, false) }
                IconButton { anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; icon: "radio"; iconSize: 18; label: qsTr("Start Radio"); iconColor: artistView.tint.fg; fill: Theme.alpha(artistView.tint.fg, 0.16); hoverFill: Theme.alpha(artistView.tint.fg, 0.26); onClicked: artistView.startRadio() }
                IconButton { visible: !!artistView.artist.editorialBio; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; icon: "info"; iconSize: 18; label: qsTr("About"); iconColor: artistView.tint.fg; fill: Theme.alpha(artistView.tint.fg, 0.14); hoverFill: Theme.alpha(artistView.tint.fg, 0.24); onClicked: artistView.scrollToBottom() }
            }
        }
    }

    ColumnLayout {
        id: col
        anchors { top: hero.bottom; left: parent.left; right: parent.right; topMargin: 26; leftMargin: 36; rightMargin: 36 }
        spacing: 30

        Text {
            visible: !artistView.detail.loading && !artistView.artist.name
            text: qsTr("This artist page could not be loaded.")
            font.family: Theme.fontFamily; font.pixelSize: 15
            color: Theme.textSecondary
        }
        PageSkeleton { visible: !!artistView.detail.loading; Layout.fillWidth: true; kind: "artist"; tile: artistView.tile }
        GridLayout {
            id: top
            readonly property var latest: artistView.artist.latest || null
            readonly property bool beside: latest !== null && artistView.width >= 820
            visible: artistView.topSongs.length > 0
            Layout.fillWidth: true
            columns: beside ? 2 : 1
            columnSpacing: 36; rowSpacing: 26
            // The newest release beside the songs, as at Apple
            ColumnLayout {
                visible: top.latest !== null
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 200; Layout.maximumWidth: 200
                spacing: 12
                SectionTitle { text: qsTr("Latest Release") }
                AlbumCard { cardWidth: 200; albumData: top.latest || ({}); onClicked: artistView.openAlbum(top.latest); onPlayClicked: artistView.playAlbum(top.latest); onMenuRequested: function(_, gx, gy) { artistView.openAlbumMenu(top.latest, gx, gy) } }
                Text { Layout.topMargin: -8; text: artistView.artist.latestDate ? new Date(artistView.artist.latestDate + "T12:00:00").toLocaleDateString(Qt.locale(), Locale.LongFormat).replace(/^[^\d]*?, | [^\d ]+$/g, "") : ""; font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary }
            }
            ColumnLayout {
                visible: artistView.topSongs.length > 0
                Layout.fillWidth: true
                spacing: 10
                SectionTitle { text: qsTr("Top Songs"); link: true; onClicked: artistView.seeAll("artists/" + artistView.artist.id + "/top-songs", qsTr("Top Songs by %1").arg(artistView.artist.name)) }
                GridLayout {
                    Layout.fillWidth: true
                    id: songGrid
                    columns: artistView.width >= (top.beside ? 1180 : 940) ? 3 : 2
                    columnSpacing: 20
                    rowSpacing: 0
                    Repeater {
                        // Whole rows only
                        model: artistView.topSongs.slice(0, Math.max(songGrid.columns, Math.floor(artistView.topSongs.length / songGrid.columns) * songGrid.columns))
                        TrackTile {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            track: modelData
                            showArtist: false; showAlbum: true
                            currentTrackId: artistView.currentTrackId
                            isPlaying: artistView.isPlaying
                            onPlayed: artistView.playTrackList(artistView.topSongs, index, false)
                            onMenuRequested: function(gx, gy) { artistView.openTrackMenu(modelData, gx, gy) }
                        }
                    }
                }
            }
        }
        ShelfRow {
            // Until Apple's own rows are here
            visible: !artistView.shelves.length && items.length > 0
            title: qsTr("Albums"); items: artistView.albums; tile: artistView.tile
            onOpened: function(x) { artistView.openAlbum(x) }
            onPlayed: function(x) { artistView.playAlbum(x) }
            onMenuRequested: function(x, gx, gy) { artistView.openAlbumMenu(x, gx, gy) }
        }
        Repeater {
            model: artistView.shelves
            ShelfRow {
                title: modelData.title; items: modelData.items; tile: artistView.tile
                link: items.length >= 8
                near: y < artistView.contentY + artistView.height * 1.6
                onTitleClicked: artistView.seeAll("artists/" + artistView.artist.id + "/" + modelData.id, title)
                onOpened: function(x) { artistView.openItem(x) }
                onPlayed: function(x) { artistView.playItem(x) }
                onMenuRequested: function(x, gx, gy) { artistView.openItemMenu(x, gx, gy) }
            }
        }
        ColumnLayout {
            visible: !!artistView.artist.editorialBio
            Layout.fillWidth: true
            Layout.maximumWidth: 760
            spacing: 8
            SectionTitle { text: qsTr("About") }
            Text { Layout.fillWidth: true; textFormat: Text.StyledText; text: artistView.artist.editorialBio || ""; font.family: Theme.fontFamily; font.pixelSize: 13; lineHeight: 1.25; color: Theme.textSecondary; wrapMode: Text.WordWrap }
        }
    }
}
