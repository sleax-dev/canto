import QtQuick
import QtQuick.Layouts

Item {
    id: albView
    property bool localOnly: false
    property bool byTitle: false
    readonly property real tile: Theme.tileWidth(width, width > 1150 ? 6 : 5, 20, 140, 210)
    property var albums: []
    // Filled when it is looked at for the first time
    property bool seen: false
    onVisibleChanged: if (visible) seen = true
    Component.onCompleted: if (visible) seen = true

    signal openAlbum(var album)
    signal playAlbum(var album)
    signal openAlbumMenu(var album, real gx, real gy)
    signal openFolderPicker()
    signal addFiles()

    property string order: ""
    onLocalOnlyChanged: order = ""
    onByTitleChanged: order = ""
    property bool wall: false
    property int wallSize: 140
    signal viewPicked(string view)
    signal wallSizePicked(int size)

    // Through the rainbow, with the covers that have hardly any color at the end, dark to light
    function colorPlace(a) {
        var c = Qt.color(a.palette && a.palette.length ? a.palette[0] : "#808080")
        var grey = c.hslHue < 0 || c.hslSaturation < 0.18 || c.hslLightness < 0.08 || c.hslLightness > 0.93
        return grey ? 2 + c.hslLightness : c.hslHue
    }
    property var filteredAlbums: {
        if (!seen) return []
        var list = localOnly ? albums.filter(function(a) { return a.source === "local" }) : albums.slice()
        var by = order || (byTitle ? "title" : "")
        if (!by) return list
        if (by === "year") return list.sort(function(a, b) { return b.year - a.year })
        if (by === "color") return list.map(function(a) { return { at: albView.colorPlace(a), album: a } }).sort(function(a, b) { return a.at - b.at }).map(function(x) { return x.album })
        return list.sort(function(a, b) { return String(a[by]).localeCompare(String(b[by])) })
    }

    // Only the cards on screen exist; building a whole library at once froze the window
    GridView {
        id: grid
        anchors { fill: parent; leftMargin: albView.wall ? 0 : 36; rightMargin: albView.wall ? 0 : 16 }
        // As many covers as come closest to the wanted size, always filling the whole width
        readonly property int across: Math.max(2, Math.round(width / (sizer.live > 0 ? sizer.live : albView.wallSize)))
        clip: true
        model: albView.filteredAlbums
        cellWidth: albView.wall ? width / across - 0.001 : albView.tile + 20
        cellHeight: albView.wall ? width / across : albView.tile + 68
        cacheBuffer: 500
        reuseItems: true
        boundsBehavior: Flickable.StopAtBounds
        bottomMargin: 76
        SmoothScroll { flick: grid; place: albView.order + (albView.wall ? "wall" : "") + (albView.localOnly ? "local" : albView.byTitle ? "albums" : "recent") }
        header: Item {
            width: grid.width; height: top.implicitHeight
            ColumnLayout {
            id: top
            x: albView.wall ? 36 : 0
            width: grid.width - (albView.wall ? 72 : 20)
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
                Row {
                    visible: albView.wall && albView.filteredAlbums.length > 0
                    spacing: 8
                    SfIcon { anchors.verticalCenter: parent.verticalCenter; width: 11; height: 11; name: "picture"; color: Theme.textSecondary }
                    Scrubber {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 90; height: 22
                        label: qsTr("Cover size")
                        value: ((sizer.live > 0 ? sizer.live : albView.wallSize) - 80) / 200
                        fill: Theme.textSecondary
                        onMoved: function(v) { sizer.live = Math.round(80 + v * 200); sizer.restart() }
                    }
                    SfIcon { anchors.verticalCenter: parent.verticalCenter; width: 17; height: 17; name: "picture"; color: Theme.textSecondary }
                }
                Picker {
                    visible: albView.filteredAlbums.length > 0
                    options: (albView.byTitle ? [["", qsTr("Title")]] : [["", qsTr("Newest first")], ["title", qsTr("Title")]]).concat([["artist", qsTr("Artist")], ["year", qsTr("Year")], ["color", qsTr("Color")]])
                    value: albView.order
                    onPicked: function(v) { albView.order = v }
                }
                Segments {
                    visible: albView.filteredAlbums.length > 0
                    options: [["grid", qsTr("Grid")], ["wall", qsTr("Wall")]]
                    value: albView.wall ? "wall" : "grid"
                    onPicked: function(v) { albView.viewPicked(v) }
                }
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
        }
        delegate: albView.wall ? coverTile : card
        opacity: 1
        NumberAnimation { id: appear; target: grid; property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
        Connections { target: albView; function onWallChanged() { appear.restart() } function onOrderChanged() { appear.restart() } }
    }

    // Kept while the size is being dragged; stored once it rests
    Timer { id: sizer; property int live: 0; interval: 500; onTriggered: albView.wallSizePicked(live) }

    Component {
        id: card
        AlbumCard {
            albumData: modelData
            cardWidth: albView.tile
            onClicked: function(a) { albView.openAlbum(a) }
            onPlayClicked: function(a) { albView.playAlbum(a) }
            onMenuRequested: function(a, gx, gy) { albView.openAlbumMenu(a, gx, gy) }
        }
    }
    // A cover edge to edge with its neighbours; name and buttons come with the pointer
    Component {
        id: coverTile
        Item {
            id: cell
            readonly property var album: modelData
            readonly property bool hovered: area.containsMouse || play.containsMouse || more.containsMouse
            width: grid.cellWidth; height: grid.cellHeight
            clip: true
            onHoveredChanged: Nav.hover(album, hovered)
            Accessible.role: Accessible.Button
            Accessible.name: album.title + ", " + album.artist
            Accessible.onPressAction: albView.openAlbum(album)
            // One pixel over the edge, or the page shines through between two covers
            Rectangle { anchors { fill: parent; margins: -1 } color: cell.album.palette && cell.album.palette.length ? cell.album.palette[0] : Theme.bgSurface2 }
            Image {
                readonly property int px: cell.width * Screen.devicePixelRatio > 300 ? 600 : 300
                anchors { fill: parent; margins: -1 }
                source: String(cell.album.artworkUrl || "").replace("/600x600bb.", "/" + px + "x" + px + "bb.")
                sourceSize: Qt.size(px, px)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                // While the size is dragged the smaller picture stays until the larger one is there. A tile
                // that is used again for another album shows its color meanwhile, not the cover before it
                retainWhileLoading: true
                property string shownFor: ""
                visible: status === Image.Ready || shownFor === cell.album.id
                onStatusChanged: if (status === Image.Ready) shownFor = cell.album.id
                scale: cell.hovered && !Theme.reducedMotion ? 1.05 : 1
                Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            }
            Rectangle {
                anchors { fill: parent; margins: -1 }
                opacity: cell.hovered ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
                gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.18) } GradientStop { position: 0.45; color: Qt.rgba(0, 0, 0, 0.18) } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.84) } }
                Column {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
                    Text { width: parent.width; text: cell.album.title; font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold; color: "#FFFFFF"; elide: Text.ElideRight }
                    Text { width: parent.width; text: cell.album.artist; font.family: Theme.fontFamily; font.pixelSize: 12; color: Qt.rgba(1, 1, 1, 0.78); elide: Text.ElideRight }
                }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: function(m) {
                    if (m.button !== Qt.RightButton) { albView.openAlbum(cell.album); return }
                    var p = mapToItem(null, m.x, m.y)
                    albView.openAlbumMenu(cell.album, p.x, p.y)
                }
            }
            IconButton { id: play; visible: cell.hovered; anchors { left: parent.left; top: parent.top; margins: 8 } width: 30; height: 30; icon: "play"; iconSize: 14; iconColor: "#FFFFFF"; label: qsTr("Play"); fill: Qt.rgba(0.12, 0.12, 0.13, 0.78); hoverFill: Qt.rgba(0.30, 0.30, 0.32, 0.95); onClicked: albView.playAlbum(cell.album) }
            IconButton { id: more; visible: cell.hovered && cell.width > 96; anchors { right: parent.right; top: parent.top; margins: 8 } width: 30; height: 30; icon: "more"; iconSize: 15; iconColor: "#FFFFFF"; label: qsTr("More"); fill: Qt.rgba(0.12, 0.12, 0.13, 0.78); hoverFill: Qt.rgba(0.30, 0.30, 0.32, 0.95); onClicked: function(gx, gy) { albView.openAlbumMenu(cell.album, gx, gy) } }
        }
    }
}
