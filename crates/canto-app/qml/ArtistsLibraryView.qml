import QtQuick
import QtQuick.Layouts

// Iconic macOS Apple Music Master-Detail Artists Split View
Item {
    id: artistsView
    property var tracks: []
    property var albums: []
    // Filled when it is looked at for the first time
    property bool seen: false
    onVisibleChanged: if (visible) seen = true
    Component.onCompleted: if (visible) seen = true
    property string currentTrackId: ""
    property bool isPlaying: false
    property string selectedArtist: ""

    signal playTrackList(var list, int startIndex, bool shuffle)
    signal openAlbum(var album)
    signal openTrackMenu(var track, real gx, real gy)

    // Group artists dynamically from library tracks
    property var artistGroups: {
        var map = {}
        var list = []
        var src = seen ? artistsView.tracks || [] : []
        for (var i = 0; i < src.length; i++) {
            var t = src[i]
            var name = (t.artist && t.artist.length > 0) ? t.artist : qsTr("Unknown Artist")
            if (!map[name]) {
                map[name] = { name: name, artworkUrl: t.artworkUrl || "", tracks: [], count: 0 }
                list.push(map[name])
            }
            map[name].tracks.push(t)
            map[name].count++
            if (!map[name].artworkUrl && t.artworkUrl) map[name].artworkUrl = t.artworkUrl
        }
        list.sort(function(a, b) { return a.name.localeCompare(b.name) })
        return list
    }

    property var activeGroup: {
        var g = artistsView.artistGroups
        if (!g.length) return null
        for (var i = 0; i < g.length; i++) {
            if (g[i].name === artistsView.selectedArtist) return g[i]
        }
        return g[0]
    }

    // Empty state
    ColumnLayout {
        anchors.centerIn: parent
        visible: artistsView.artistGroups.length === 0
        spacing: 12
        SfIcon { Layout.alignment: Qt.AlignHCenter; width: 42; height: 42; name: "user"; color: Theme.textTertiary }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: qsTr("No artists in your library yet")
            font.family: Theme.fontFamily; font.pixelSize: 18; font.weight: Font.Bold; color: Theme.textPrimary
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: qsTr("Add songs to your favorites or scan a local music folder.")
            font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textSecondary
        }
    }

    RowLayout {
        anchors.fill: parent
        visible: artistsView.artistGroups.length > 0
        spacing: 0

        // LEFT PANE: Alphabetical Artist List (250px)
        Item {
            Layout.preferredWidth: Math.min(250, artistsView.width * 0.34)
            Layout.fillHeight: true

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 24
                anchors.leftMargin: 16
                anchors.rightMargin: 10
                spacing: 10

                Text {
                    Layout.leftMargin: 8
                    text: qsTr("Artists")
                    font.family: Theme.fontFamily
                    font.pixelSize: 24
                    font.weight: Font.Bold
                    color: Theme.textPrimary
                }

                ListView {
                    id: artistList
                    SmoothScroll { flick: artistList }
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 2
                    model: artistsView.artistGroups
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 44
                        radius: 9
                        property bool isSel: artistsView.activeGroup && artistsView.activeGroup.name === modelData.name
                        color: isSel ? Theme.bgActivePill : (aRowA.containsMouse ? Theme.bgHover : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 10
                            spacing: 10

                            Item {
                                Layout.preferredWidth: 30; Layout.preferredHeight: 30
                                Rectangle { anchors.fill: parent; radius: 15; color: Theme.bgSurface2 }
                                RoundedImage { anchors.fill: parent; radius: 15; source: modelData.artworkUrl || "" }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.weight: isSel ? Font.DemiBold : Font.Medium
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: aRowA
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: artistsView.selectedArtist = modelData.name
                        }
                    }
                }
            }

            Rectangle {
                anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
                width: 1; color: Theme.hairline
            }
        }

        // RIGHT PANE: Selected Artist Tracks
        SmoothFlickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: rightCol.implicitHeight + 80

            ColumnLayout {
                id: rightCol
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: 28
                anchors.leftMargin: 28
                anchors.rightMargin: 28
                spacing: 18

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    Item {
                        Layout.preferredWidth: 72; Layout.preferredHeight: 72
                        Rectangle { anchors.fill: parent; radius: 36; color: Theme.bgSurface2 }
                        RoundedImage { anchors.fill: parent; radius: 36; source: artistsView.activeGroup ? artistsView.activeGroup.artworkUrl : "" }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: artistsView.activeGroup ? artistsView.activeGroup.name : ""
                            font.family: Theme.fontFamily; font.pixelSize: 28; font.weight: Font.Bold; color: Theme.textPrimary
                        }
                        RowLayout {
                            spacing: 10
                            PillButton { text: qsTr("Play"); icon: "play"; onClicked: if (artistsView.activeGroup) artistsView.playTrackList(artistsView.activeGroup.tracks, 0, false) }
                            IconButton { icon: "shuffle"; label: qsTr("Shuffle play"); iconSize: 16; fill: Theme.pillBg; hoverFill: Theme.bgSurface2; onClicked: if (artistsView.activeGroup) artistsView.playTrackList(artistsView.activeGroup.tracks, 0, true) }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Repeater {
                        model: artistsView.activeGroup ? artistsView.activeGroup.tracks : []
                        TrackTile {
                            Layout.fillWidth: true
                            track: modelData
                            showArtist: false; showAlbum: true
                            currentTrackId: artistsView.currentTrackId
                            isPlaying: artistsView.isPlaying
                            onPlayed: artistsView.playTrackList(artistsView.activeGroup.tracks, index, false)
                            onMenuRequested: function(gx, gy) { artistsView.openTrackMenu(modelData, gx, gy) }
                        }
                    }
                }
            }
        }
    }
}
