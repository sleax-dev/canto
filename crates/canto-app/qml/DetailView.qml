import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

// Album and playlist page. Apple paints the page in the cover's own colors, which the catalog
// delivers as a background plus text colors that are readable on it.
SmoothFlickable {
    id: page
    property string kind: "album" // "album" | "playlist"
    property var info: ({})
    property var tracks: []
    property bool loading: false
    property string currentTrackId: ""
    property bool isPlaying: false
    property bool isPinned: false
    property string highlightId: ""   // song a link pointed at
    property real bottomRightRadius: 0

    signal playTrackList(var list, int startIndex, bool shuffle)
    signal toggleFavorite(var track)
    signal addToLibrary()
    property var shelves: [] // what Apple lists under the songs
    signal openItem(var item)
    signal seeAll(string key, string title)
    signal playItem(var item)
    signal openItemMenu(var item, real gx, real gy)
    readonly property bool ownList: !isAlbum && String(info.id || "").indexOf("am_pl_p.") === 0 // already in the library
    // A list without its own picture shows its first four covers, as at Apple
    readonly property var covers: {
        var out = []
        for (var i = 0; !info.artworkUrl && i < tracks.length && out.length < 4; i++)
            if (tracks[i].artworkUrl && out.indexOf(tracks[i].artworkUrl) < 0) out.push(tracks[i].artworkUrl)
        return out
    }
    signal togglePin()
    signal startRadio()
    // What the list shows after searching and sorting
    property string order: ""
    readonly property bool searchable: tracks.length > 8
    readonly property var rows: {
        var words = find.text.trim().toLocaleLowerCase().split(/\s+/), list = tracks
        if (words[0]) list = list.filter(function(t) { var all = (t.title + " " + t.artist + " " + t.album).toLocaleLowerCase(); return words.every(function(w) { return all.indexOf(w) >= 0 }) })
        if (!order) return list
        return list.slice().sort(order === "time" ? function(a, b) { return a.durationMs - b.durationMs } : function(a, b) { return String(a[page.order]).localeCompare(String(b[page.order])) })
    }
    signal openTrackMenu(var track, real gx, real gy)
    signal openMenu(real gx, real gy)

    readonly property bool isAlbum: kind === "album"
    readonly property var colors: {
        if (info.source === "apple_music" && info.artworkUrl && info.palette && info.palette.length >= 3) return info.palette
        // Four covers instead of one picture: the liveliest of them colors the page
        var best = null, most = -1
        for (var i = 0; !isAlbum && !info.artworkUrl && i < tracks.length; i++) {
            var t = tracks[i]
            if (t.source !== "apple_music" || covers.indexOf(t.artworkUrl) < 0 || !t.palette || t.palette.length < 3) continue
            var c = Qt.color(t.palette[0]), s = c.hslSaturation * (1 - Math.abs(2 * c.hslLightness - 1))
            if (s > most) { most = s; best = t.palette }
        }
        return best
    }
    readonly property bool tinted: colors !== null
    readonly property var tint: tinted ? Theme.pageTint(colors) : null
    readonly property color bg: tint ? tint.bg : Theme.alpha(Theme.bgCanvas, 0)
    readonly property color fg: tint ? tint.fg : Theme.textPrimary
    readonly property color fgDim: Theme.alpha(fg, 0.72)
    readonly property color hair: Theme.alpha(fg, 0.14)
    readonly property color btn: Theme.alpha(fg, 0.13)
    readonly property bool narrow: width < 620
    readonly property int totalMinutes: {
        var ms = 0
        for (var i = 0; i < tracks.length; i++) ms += tracks[i].durationMs || 0
        return Math.max(1, Math.round(ms / 60000))
    }

    contentHeight: col.y + col.implicitHeight + 72
    onInfoChanged: if (info.id !== shownId) { shownId = info.id || ""; contentY = 0; find.text = ""; order = "" }
    property string shownId: ""
    onVisibleChanged: if (visible) paper.enter()
    PagePaper { id: paper; parent: page; tint: page.tint; bottomRightRadius: page.bottomRightRadius }

    ColumnLayout {
        id: col
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 32; leftMargin: 36; rightMargin: 36 }
        spacing: 26

        GridLayout {
            Layout.fillWidth: true
            columns: page.narrow ? 1 : 2
            columnSpacing: 30
            rowSpacing: 18

            Item {
                Layout.preferredWidth: page.narrow ? 200 : Math.min(270, page.width * 0.28)
                Layout.preferredHeight: Layout.preferredWidth
                ShaderEffect {
                    visible: GraphicsInfo.api !== GraphicsInfo.Software
                    x: -44; y: -34
                    width: parent.width + 88; height: parent.height + 88
                    property real u_radius: 8
                    property real u_sigma: 15
                    property real u_opacity: page.bg.hslLightness > 0.6 && page.tinted ? 0.12 : 0.22
                    property size u_boxSize: Qt.size(parent.width, parent.height)
                    property size u_totalSize: Qt.size(width, height)
                    fragmentShader: "qrc:/canto/shaders/soft_shadow.frag.qsb"
                }
                MouseArea { anchors.fill: parent; z: 2; enabled: !!page.info.artworkUrl; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: Nav.coverRequested(page.info.artworkUrl, page.info.title || page.info.name) }
                Rectangle { anchors.fill: parent; radius: 8; color: Theme.bgSurface2; SfIcon { anchors.centerIn: parent; width: 56; height: 56; name: page.isAlbum ? "music" : "playlist"; color: Theme.textTertiary } }
                RoundedImage { anchors.fill: parent; radius: 8; source: page.info.artworkUrl || (page.covers.length && page.covers.length < 4 ? page.covers[0] : "") }
                Item { id: gridMask; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 8 } }
                Grid {
                    anchors.fill: parent
                    visible: page.covers.length === 4
                    columns: 2
                    layer.enabled: visible && GraphicsInfo.api !== GraphicsInfo.Software
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: gridMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                    Repeater {
                        model: page.covers.length === 4 ? page.covers : []
                        Image {
                            width: parent.width / 2; height: width
                            source: modelData; asynchronous: true; fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(400, 400)
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: page.info.title || page.info.name || (page.loading ? " " : "")
                    font.family: Theme.fontDisplay; font.pixelSize: 26; font.weight: Font.Bold; font.letterSpacing: -0.3
                    color: page.fg
                    wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
                }
                Text {
                    visible: page.isAlbum && text.length > 0
                    Layout.fillWidth: true
                    text: page.info.artist || ""
                    font.family: Theme.fontDisplay; font.pixelSize: 25; font.letterSpacing: -0.3
                    font.underline: artistArea.containsMouse
                    color: page.fg
                    elide: Text.ElideRight
                    MouseArea {
                        id: artistArea
                        width: Math.min(parent.implicitWidth, parent.width); height: parent.height
                        enabled: !!page.info.artist
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: Nav.artistRequested(page.info)
                    }
                }
                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    text: {
                        var p = []
                        if (!page.isAlbum) p.push(page.info.isSmart ? qsTr("Smart Playlist") : qsTr("Playlist"))
                        if (page.info.genre) p.push(page.info.genre)
                        if (page.info.year) p.push(page.info.year)
                        if (page.info.isAtmos) p.push("Dolby Atmos")
                        if (page.info.isHiRes) p.push("Hi-Res Lossless")
                        else if (page.info.isLossless) p.push("Lossless")
                        return p.join(" · ")
                    }
                    font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                    color: page.fgDim
                    elide: Text.ElideRight
                }
                Text {
                    id: note
                    property bool expanded: false
                    visible: text.length > 0
                    Layout.fillWidth: true
                    Layout.maximumWidth: 560
                    Layout.topMargin: 16
                    // Apple marks up these notes with <i>/<b>
                    textFormat: Text.StyledText
                    text: page.isAlbum ? (page.info.editorialNote || "") : (page.info.description || "")
                    font.family: Theme.fontFamily; font.pixelSize: 13
                    lineHeight: 1.1
                    color: page.fgDim
                    wrapMode: Text.WordWrap
                    maximumLineCount: expanded ? 40 : 3
                    elide: Text.ElideRight
                    MouseArea { anchors.fill: parent; enabled: note.truncated || note.expanded; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: note.expanded = !note.expanded }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 20
                    spacing: 10
                    IconButton { Layout.preferredWidth: 34; Layout.preferredHeight: 34; enabled: page.tracks.length > 0; icon: "shuffle"; label: qsTr("Shuffle play"); iconSize: 16; iconColor: page.fg; fill: page.btn; hoverFill: Theme.alpha(page.fg, 0.24); onClicked: page.playTrackList(page.tracks, 0, true) }
                    PillButton { Layout.preferredWidth: 124; enabled: page.tracks.length > 0; icon: "play"; text: qsTr("Play"); fill: page.tinted ? page.fg : Theme.solidButton; textColor: page.tinted ? page.bg : Theme.solidButtonText; onClicked: page.playTrackList(page.tracks, 0, false) }
                    IconButton { visible: page.info.source === "apple_music" && !page.ownList; Layout.preferredWidth: 34; Layout.preferredHeight: 34; icon: "plus"; label: qsTr("Add to library"); iconSize: 16; iconColor: page.fg; fill: page.btn; hoverFill: Theme.alpha(page.fg, 0.24); onClicked: page.addToLibrary() }
                    IconButton { Layout.preferredWidth: 34; Layout.preferredHeight: 34; icon: "pin"; label: page.isPinned ? qsTr("Unpin") : qsTr("Pin"); iconSize: 16; iconColor: !page.isPinned ? page.fg : page.tinted ? page.bg : Theme.solidButtonText; fill: page.isPinned ? page.fg : page.btn; hoverFill: page.isPinned ? page.fg : Theme.alpha(page.fg, 0.24); onClicked: page.togglePin() }
                    Item { Layout.fillWidth: true }
                    IconButton { Layout.preferredWidth: 34; Layout.preferredHeight: 34; icon: "more"; label: qsTr("More"); iconSize: 17; iconColor: page.fg; fill: page.btn; hoverFill: Theme.alpha(page.fg, 0.24); onClicked: function(gx, gy) { page.openMenu(gx, gy) } }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            RowLayout {
                visible: page.searchable
                Layout.fillWidth: true
                Layout.bottomMargin: 12
                spacing: 10
                FilterField { id: find; Layout.preferredWidth: Math.min(240, page.width * 0.35); textColor: page.fg; fill: page.btn }
                Item { Layout.fillWidth: true }
                Picker {
                    options: [["", page.isAlbum ? qsTr("Album order") : qsTr("List order")], ["title", qsTr("Title")]].concat(page.isAlbum ? [] : [["artist", qsTr("Artist")], ["album", qsTr("Album")]]).concat([["time", qsTr("Time")]])
                    value: page.order; textColor: page.fg; fill: page.btn
                    onPicked: function(v) { page.order = v }
                }
            }
            Text { visible: page.tracks.length > 0 && !page.rows.length; Layout.topMargin: 10; text: qsTr("Nothing found in this list"); font.family: Theme.fontFamily; font.pixelSize: 13; color: page.fgDim }

            PageSkeleton {
                visible: page.loading && !page.tracks.length
                Layout.fillWidth: true
                kind: "songs"; covers: !page.isAlbum; rowHeight: page.isAlbum ? 46 : 54
            }
            Text {
                visible: !page.loading && !page.tracks.length
                text: page.isAlbum ? qsTr("The songs could not be loaded.") : qsTr("This playlist has no songs yet.")
                font.family: Theme.fontFamily; font.pixelSize: 13; color: page.fgDim
            }

            // Blocks of 50, each built once it comes near the screen: long lists open at once
            Repeater {
                model: Math.ceil(page.rows.length / 50)
                Loader {
                    id: chunk
                    readonly property int base: index * 50
                    readonly property real rowHeight: page.isAlbum ? 46 : 54
                    readonly property bool near: base * rowHeight < page.contentY + page.height * 2
                    property bool built: false
                    onNearChanged: if (near) built = true
                    Component.onCompleted: if (near) built = true
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(50, page.rows.length - base) * rowHeight
                    active: built
                    sourceComponent: ColumnLayout {
                        spacing: 0
                        Repeater {
                            model: chunk.active ? page.rows.slice(chunk.base, chunk.base + 50) : []
                            Rectangle {
                                id: row
                                readonly property bool isCurrent: modelData.id === page.currentTrackId
                                readonly property bool marked: page.highlightId.length > 0 && modelData.appleId === page.highlightId
                                readonly property bool hovered: area.containsMouse || fav.containsMouse || more.containsMouse || rowArtist.hovered || rowAlbum.hovered
                                readonly property bool favorite: Theme.isFavorite(modelData)
                                readonly property bool showArtist: !page.isAlbum || (!!modelData.artist && modelData.artist !== page.info.artist)
                                Layout.fillWidth: true
                                Layout.preferredHeight: page.isAlbum ? 46 : 54
                                radius: 7
                                color: isCurrent || marked ? Theme.alpha(page.fg, 0.14) : hovered ? Theme.alpha(page.fg, 0.08) : "transparent"

                                Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; color: page.hair; visible: !row.hovered && !row.isCurrent }

                                RowLayout {
                                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                    spacing: 12

                                    Item {
                                        Layout.preferredWidth: page.isAlbum ? 24 : 40
                                        Layout.preferredHeight: page.isAlbum ? 24 : 40
                                        Rectangle { visible: !page.isAlbum; anchors.fill: parent; radius: 5; color: page.btn }
                                        RoundedImage { visible: !page.isAlbum; anchors.fill: parent; radius: 5; source: page.isAlbum ? "" : (modelData.artworkUrl || "") }
                                        Rectangle { visible: !page.isAlbum && (row.hovered || row.isCurrent); anchors.fill: parent; radius: 5; color: Qt.rgba(0, 0, 0, 0.46) }
                                        Text {
                                            anchors.centerIn: parent
                                            visible: page.isAlbum && !row.isCurrent && !row.hovered
                                            text: modelData.trackNumber > 0 ? modelData.trackNumber : chunk.base + index + 1
                                            font.family: Theme.fontFamily; font.pixelSize: 13; font.features: ({ "tnum": 1 })
                                            color: page.fgDim
                                        }
                                        PlayingEqBars { anchors.centerIn: parent; visible: row.isCurrent && !row.hovered; playing: page.isPlaying; barColor: page.isAlbum ? page.fg : "#FFFFFF" }
                                        SfIcon { anchors.centerIn: parent; visible: row.hovered; width: 15; height: 15; name: row.isCurrent && page.isPlaying ? "pause" : "play"; color: page.isAlbum ? page.fg : "#FFFFFF" }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Row {
                                            id: titleRow
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                width: Math.min(implicitWidth, titleRow.width - (modelData.isExplicit ? 19 : 0))
                                                text: modelData.title || ""
                                                font.family: Theme.fontFamily; font.pixelSize: 13
                                                font.weight: row.isCurrent ? Font.DemiBold : Font.Normal
                                                color: page.fg
                                                elide: Text.ElideRight
                                            }
                                            ExplicitBadge { visible: !!modelData.isExplicit; fg: page.fgDim; anchors.verticalCenter: parent.verticalCenter }
                                        }
                                        TrackLine { id: rowArtist; visible: row.showArtist; Layout.fillWidth: true; track: modelData; showAlbum: false; color: page.fgDim }
                                    }
                                    TrackLine { id: rowAlbum; visible: !page.isAlbum && page.width > 760; Layout.preferredWidth: page.width * 0.26; track: modelData; showArtist: false; color: page.fgDim }
                                    IconButton {
                                        id: fav
                                        Layout.preferredWidth: 26; Layout.preferredHeight: 26
                                        opacity: row.favorite || row.hovered ? 1 : 0
                                        icon: row.favorite ? "star-fill" : "star"; label: qsTr("Favorite")
                                        iconSize: 13; iconColor: row.favorite ? page.fg : page.fgDim; hoverFill: page.btn
                                        onClicked: page.toggleFavorite(modelData)
                                    }
                                    Text {
                                        Layout.preferredWidth: 38
                                        horizontalAlignment: Text.AlignRight
                                        text: Theme.formatTime(modelData.durationMs)
                                        font.family: Theme.fontFamily; font.pixelSize: 12; font.features: ({ "tnum": 1 })
                                        color: page.fgDim
                                    }
                                    IconButton {
                                        id: more
                                        Layout.preferredWidth: 28; Layout.preferredHeight: 28
                                        icon: "more"; label: qsTr("More")
                                        iconSize: 15; iconColor: page.fgDim; hoverFill: page.btn
                                        onClicked: function(gx, gy) { page.openTrackMenu(modelData, gx, gy) }
                                    }
                                }
                                SongArea {
                                    id: area
                                    anchors.fill: parent
                                    z: -1
                                    song: modelData
                                    onPicked: page.playTrackList(page.rows, chunk.base + index, false)
                                    onMenuRequested: function(gx, gy) { page.openTrackMenu(modelData, gx, gy) }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                visible: page.tracks.length > 0
                Layout.topMargin: 16
                text: qsTr("%n song(s)", "", page.tracks.length) + ", " + qsTr("%n minute(s)", "", page.totalMinutes)
                      + (page.info.recordLabel ? "\n℗ " + (page.info.year || "") + " " + page.info.recordLabel : "")
                font.family: Theme.fontFamily; font.pixelSize: 12; lineHeight: 1.25
                color: page.fgDim
            }
        }

        Repeater {
            model: page.shelves
            ShelfRow {
                title: modelData.title; items: modelData.items
                link: items.length >= 8
                onTitleClicked: page.seeAll("albums/" + page.info.catalogId + "/" + modelData.id, title)
                tile: Theme.tileWidth(page.width, page.width > 1150 ? 6 : 5, 20, 140, 210)
                onOpened: function(x) { page.openItem(x) }
                onPlayed: function(x) { page.playItem(x) }
                onMenuRequested: function(x, gx, gy) { page.openItemMenu(x, gx, gy) }
            }
        }
    }
}
