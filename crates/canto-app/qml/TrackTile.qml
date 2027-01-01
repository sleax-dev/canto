import QtQuick
import QtQuick.Layouts

// Compact song row with artwork, used in every song grid (Home, New, Search, Artist)
Rectangle {
    id: tile
    property var track: ({})
    property int rank: 0
    property string currentTrackId: ""
    property bool isPlaying: false
    property bool showArtist: true
    property bool showAlbum: false
    readonly property bool isCurrent: !!track.id && track.id === currentTrackId
    readonly property bool hovered: area.containsMouse || more.containsMouse || names.hovered
    signal played()
    signal menuRequested(real gx, real gy)

    implicitHeight: 54
    radius: 8
    color: hovered ? Theme.bgHover : "transparent"

    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: tile.rank > 0 ? 86 : 58 }
        height: 1
        color: Theme.hairline
        visible: !tile.hovered
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        spacing: 10

        Text {
            visible: tile.rank > 0
            Layout.preferredWidth: 18
            horizontalAlignment: Text.AlignHCenter
            text: tile.rank
            font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
            color: Theme.textPrimary
        }
        Item {
            Layout.preferredWidth: 42
            Layout.preferredHeight: 42
            Rectangle { anchors.fill: parent; radius: 5; color: Theme.bgSurface2 }
            RoundedImage { anchors.fill: parent; radius: 5; source: tile.track.artworkUrl || "" }
            Rectangle {
                anchors.fill: parent; radius: 5
                visible: tile.hovered || tile.isCurrent
                color: Qt.rgba(0, 0, 0, 0.46)
                PlayingEqBars { anchors.centerIn: parent; visible: tile.isCurrent && !tile.hovered; playing: tile.isPlaying; barColor: "#FFFFFF" }
                SfIcon { anchors.centerIn: parent; visible: tile.hovered; width: 15; height: 15; name: tile.isCurrent && tile.isPlaying ? "pause" : "play"; color: "#FFFFFF" }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Row {
                id: titleRow
                Layout.fillWidth: true
                spacing: 5
                Text {
                    width: Math.min(implicitWidth, titleRow.width - (tile.track.isExplicit ? 18 : 0))
                    text: tile.track.title || ""
                    font.family: Theme.fontFamily; font.pixelSize: 13
                    font.weight: tile.isCurrent ? Font.DemiBold : Font.Normal
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }
                ExplicitBadge { visible: !!tile.track.isExplicit; anchors.verticalCenter: parent.verticalCenter }
            }
            TrackLine { id: names; Layout.fillWidth: true; track: tile.track; showArtist: tile.showArtist; showAlbum: tile.showAlbum }
        }
        IconButton {
            id: more
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            opacity: tile.hovered ? 1 : 0.55
            icon: "more"; iconSize: 15; iconColor: Theme.textSecondary
            label: qsTr("More")
            onClicked: function(gx, gy) { tile.menuRequested(gx, gy) }
        }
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
                var p = mapToItem(null, m.x, m.y)
                tile.menuRequested(p.x, p.y)
            } else tile.played()
        }
    }
}
