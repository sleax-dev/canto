import QtQuick
import QtQuick.Layouts

// Songs table. Columns share one set of widths with the header, so they always line up.
Item {
    id: songsView
    property string heading: ""
    property var all: []
    // Filled when it is looked at for the first time
    property bool seen: false
    onVisibleChanged: if (visible) seen = true
    Component.onCompleted: if (visible) seen = true
    property string order: "" // column, and "-" before it for the other way round
    readonly property var tracks: {
        var words = find.text.trim().toLocaleLowerCase().split(/\s+/), list = seen ? all : []
        if (words[0]) list = list.filter(function(t) { var text = (t.title + " " + t.artist + " " + t.album).toLocaleLowerCase(); return words.every(function(w) { return text.indexOf(w) >= 0 }) })
        if (!order) return list
        var down = order[0] === "-" ? -1 : 1, key = order.replace("-", "")
        return list.slice().sort(key === "durationMs" ? function(a, b) { return down * (a.durationMs - b.durationMs) } : function(a, b) { return down * String(a[key]).localeCompare(String(b[key])) })
    }
    function sortBy(key) { order = order === key ? "-" + key : order === "-" + key ? "" : key }
    onHeadingChanged: { find.text = ""; order = "" }
    property string currentTrackId: ""
    property bool isPlaying: false
    signal playTrack(int index)
    signal toggleFavorite(var track)
    signal openTrackMenu(var track, real gx, real gy)

    property bool showFavorites: false
    readonly property bool favorites: showFavorites
    readonly property real inner: width - 72 - 16
    readonly property bool showAlbum: inner > 560
    readonly property real timeW: 110
    readonly property real titleW: showAlbum ? (inner - timeW) * 0.42 : (inner - timeW) * 0.58
    readonly property real artistW: showAlbum ? (inner - timeW) * 0.28 : (inner - timeW) * 0.42
    readonly property real albumW: showAlbum ? (inner - timeW) * 0.30 : 0

    Column {
        id: top
        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 24; leftMargin: 36; rightMargin: 36 }
        spacing: 16
        Item {
            width: parent.width; height: 40
            Text { id: title; text: songsView.heading; font.family: Theme.fontDisplay; font.pixelSize: 32; font.weight: Font.Bold; font.letterSpacing: -0.6; color: Theme.textPrimary }
            Row {
                visible: songsView.all.length > 0
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                FilterField { id: find; anchors.verticalCenter: parent.verticalCenter }
                PillButton { enabled: songsView.tracks.length > 0; text: qsTr("Play"); icon: "play"; onClicked: songsView.playTrack(0) }
            }
        }
        Row {
            visible: songsView.tracks.length > 0
            leftPadding: 8
            Head { width: songsView.titleW; key: "title"; text: qsTr("Song") }
            Head { width: songsView.artistW; key: "artist"; text: qsTr("Artist") }
            Head { width: songsView.albumW; key: "album"; text: qsTr("Album"); visible: songsView.showAlbum }
            Head { width: songsView.timeW - 38; key: "durationMs"; text: qsTr("Time"); horizontalAlignment: Text.AlignRight }
        }
    }

    Column {
        visible: !songsView.all.length
        anchors.centerIn: parent
        width: Math.min(420, parent.width - 72)
        spacing: 10
        SfIcon { anchors.horizontalCenter: parent.horizontalCenter; width: 40; height: 40; name: songsView.favorites ? "star" : "music"; color: Theme.textTertiary }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: songsView.favorites ? qsTr("No favorite songs yet") : qsTr("No songs in your library yet"); font.family: Theme.fontFamily; font.pixelSize: 17; font.weight: Font.Bold; color: Theme.textPrimary }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: songsView.favorites ? qsTr("Songs you star appear here.") : qsTr("Sign in with your Apple Account or add a music folder."); font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textSecondary }
    }

    ListView {
        id: songList
        SmoothScroll { flick: songList; place: songsView.heading }
        visible: songsView.tracks.length > 0
        anchors { left: parent.left; right: parent.right; top: top.bottom; bottom: parent.bottom; topMargin: 6; leftMargin: 36; rightMargin: 36 }
        clip: true
        model: songsView.tracks.length
        bottomMargin: 40
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: row
            readonly property var entry: songsView.tracks[index] || ({})
            readonly property bool isCurrent: !!entry.id && entry.id === songsView.currentTrackId
            readonly property bool hovered: area.containsMouse || fav.containsMouse || more.containsMouse || artistCell.hovered || albumCell.hovered
            readonly property bool favorite: Theme.isFavorite(entry)
            width: ListView.view.width
            height: 48
            radius: 7
            color: isCurrent ? Theme.bgActivePill : hovered ? Theme.bgHover : "transparent"
            Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; color: Theme.hairline; visible: !row.hovered && !row.isCurrent }

            Row {
                anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                Item {
                    width: songsView.titleW; height: 36
                    Item {
                        id: thumb
                        width: 36; height: 36
                        Rectangle { anchors.fill: parent; radius: 5; color: Theme.bgSurface2 }
                        RoundedImage { anchors.fill: parent; radius: 5; source: row.entry.artworkUrl || "" }
                        Rectangle {
                            anchors.fill: parent; radius: 5
                            visible: row.hovered || row.isCurrent
                            color: Qt.rgba(0, 0, 0, 0.46)
                            PlayingEqBars { anchors.centerIn: parent; visible: row.isCurrent && !row.hovered; playing: songsView.isPlaying; barColor: "#FFFFFF" }
                            SfIcon { anchors.centerIn: parent; visible: row.hovered; width: 14; height: 14; name: row.isCurrent && songsView.isPlaying ? "pause" : "play"; color: "#FFFFFF" }
                        }
                    }
                    Cell { anchors { left: thumb.right; right: parent.right; leftMargin: 12; rightMargin: row.entry.isExplicit ? 34 : 16; verticalCenter: parent.verticalCenter } text: row.entry.title || ""; color: Theme.textPrimary; font.pixelSize: 13; font.weight: row.isCurrent ? Font.DemiBold : Font.Normal }
                    ExplicitBadge { visible: !!row.entry.isExplicit; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } }
                }
                LinkText { id: artistCell; width: songsView.artistW; height: 36; rightPadding: 16; verticalAlignment: Text.AlignVCenter; font.pixelSize: 12; color: Theme.textSecondary; text: row.entry.artist || ""; onActivated: Nav.artistRequested(row.entry) }
                LinkText { id: albumCell; width: songsView.albumW; height: 36; rightPadding: 16; verticalAlignment: Text.AlignVCenter; font.pixelSize: 12; color: Theme.textSecondary; visible: songsView.showAlbum; text: row.entry.album || ""; onActivated: Nav.albumRequested(row.entry) }
                IconButton { id: fav; anchors.verticalCenter: parent.verticalCenter; width: 26; height: 26; opacity: row.favorite || row.hovered ? 1 : 0; icon: row.favorite ? "star-fill" : "star"; label: qsTr("Favorite"); iconSize: 13; iconColor: row.favorite ? Theme.textPrimary : Theme.textSecondary; onClicked: songsView.toggleFavorite(row.entry) }
                Cell { width: songsView.timeW - 26 - 38; height: 36; horizontalAlignment: Text.AlignRight; text: Theme.formatTime(row.entry.durationMs); font.features: ({ "tnum": 1 }) }
                Item { width: 8; height: 1 }
                IconButton { id: more; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; icon: "more"; label: qsTr("More"); iconSize: 15; iconColor: Theme.textSecondary; onClicked: function(gx, gy) { songsView.openTrackMenu(row.entry, gx, gy) } }
            }
            SongArea {
                id: area
                anchors.fill: parent; z: -1
                song: row.entry
                onPicked: songsView.playTrack(index)
                onMenuRequested: function(gx, gy) { songsView.openTrackMenu(row.entry, gx, gy) }
            }
        }
    }

    component Head: Text {
        property string key: ""
        readonly property int way: songsView.order === key ? 1 : songsView.order === "-" + key ? -1 : 0
        font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
        color: way || headArea.containsMouse ? Theme.textPrimary : Theme.textSecondary
        elide: Text.ElideRight
        SfIcon { visible: parent.way !== 0; x: parent.horizontalAlignment === Text.AlignRight ? parent.width - parent.implicitWidth - 14 : parent.implicitWidth + 5; anchors.verticalCenter: parent.verticalCenter; width: 9; height: 9; name: "chevron-down"; strokeWidth: 3; rotation: parent.way > 0 ? 180 : 0; color: Theme.textPrimary }
        MouseArea { id: headArea; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: songsView.sortBy(parent.key) }
    }
    component Cell: Text { verticalAlignment: Text.AlignVCenter; font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; elide: Text.ElideRight }
}
