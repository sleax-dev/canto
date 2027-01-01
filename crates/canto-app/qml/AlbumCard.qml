import QtQuick

// Square cover with title and subtitle: albums, playlists, stations, categories
Item {
    id: card
    property var albumData: ({})
    property real cardWidth: 184
    property bool playable: true
    readonly property string title: albumData.title || albumData.name || ""
    readonly property string subtitle: albumData.subtitle || albumData.artist || albumData.description || ""
    signal clicked(var album)
    signal playClicked(var album)
    signal menuRequested(var album, real gx, real gy)

    width: cardWidth
    height: cardWidth + 48
    // Apple's page items wrap the album; only real albums and songs lead to an artist
    readonly property var source: albumData.data || albumData
    readonly property bool hovered: sub.hovered || area.containsMouse || buttons.hovered

    onHoveredChanged: Nav.hover(source, hovered)
    scale: area.pressed ? 0.98 : 1.0
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

    Item {
        id: art
        width: card.cardWidth
        height: card.cardWidth
        Rectangle {
            anchors.fill: parent
            radius: 8
            color: card.albumData.palette && card.albumData.palette.length ? card.albumData.palette[0] : Theme.bgSurface2
            Loader { anchors.centerIn: parent; width: parent.width * 0.3; height: width; active: !card.albumData.artworkUrl || cover.status === Image.Error; sourceComponent: SfIcon { name: "music"; color: Qt.rgba(1, 1, 1, 0.3) } }
        }
        RoundedImage { id: cover; anchors.fill: parent; radius: 8; source: card.albumData.artworkUrl || "" }
        Rectangle {
            anchors.fill: parent
            radius: 8
            color: Qt.rgba(0, 0, 0, card.hovered ? 0.24 : 0)
            border.width: 1
            border.color: Theme.hairline
            Behavior on color { ColorAnimation { duration: 140 } }
        }
        CardButtons {
            id: buttons
            shown: card.playable && card.hovered
            onPlayed: card.playClicked(card.albumData)
            onMenuRequested: function(gx, gy) { card.menuRequested(card.albumData, gx, gy) }
        }
    }
    Text {
        id: titleText
        anchors { left: parent.left; right: parent.right; top: art.bottom; topMargin: 7 }
        text: card.title
        font.family: Theme.fontFamily; font.pixelSize: 13
        color: Theme.textPrimary
        elide: Text.ElideRight
    }
    LinkText {
        id: sub
        link: !!card.source.artist && card.subtitle === card.source.artist
        onActivated: Nav.artistRequested(card.source)
        anchors { left: parent.left; right: parent.right; top: titleText.bottom; topMargin: 1 }
        text: card.subtitle
        font.family: Theme.fontFamily; font.pixelSize: 12
        color: Theme.textSecondary
        elide: Text.ElideRight
        maximumLineCount: 1
    }

    MouseArea {
        id: area
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(m) {
            if (m.button === Qt.RightButton) {
                if (!card.playable) return
                var p = mapToItem(null, m.x, m.y)
                card.menuRequested(card.albumData, p.x, p.y)
            } else card.clicked(card.albumData)
        }
    }
}
