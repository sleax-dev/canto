import QtQuick
import QtQuick.Layouts

// Any of Apple's own pages: New, Radio, a category, a "see all" room. The sections come straight
// from Apple, so they change when Apple changes them.
SmoothFlickable {
    id: view
    property string heading: ""
    property var page: ({ loading: true, sections: [] })
    property string currentTrackId: ""
    property bool isPlaying: false

    signal openItem(var item)
    signal playItem(var item)
    signal openItemMenu(var item, real gx, real gy)
    signal openLink(string url)
    signal playTrackList(var list, int startIndex, bool shuffle)
    signal openTrackMenu(var track, real gx, real gy)
    signal retry()
    property var recent: [] // earlier searches
    signal recentPicked(string words)
    signal recentCleared()

    readonly property var sections: page && page.sections ? page.sections : []
    // A page that is one single collection reads better as a grid than as one endless shelf
    readonly property bool single: sections.length === 1
    readonly property real tile: Theme.tileWidth(width, width > 1150 ? 6 : 5, 20, 140, 210)
    readonly property real hero: Theme.tileWidth(width, width > 1000 ? 3 : 2, 20, 260, 460)
    readonly property real brick: Theme.tileWidth(width, width > 1100 ? 5 : width > 760 ? 4 : 3, 18, 120, 280)

    contentHeight: col.y + col.implicitHeight + 72

    ColumnLayout {
        id: col
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 24; leftMargin: 36; rightMargin: 36 }
        spacing: 30

        Text {
            visible: text.length > 0
            Layout.fillWidth: true
            text: view.heading || (view.page ? view.page.title : "") || ""
            font.family: Theme.fontDisplay; font.pixelSize: 32; font.weight: Font.Bold; font.letterSpacing: -0.6
            color: Theme.textPrimary
            elide: Text.ElideRight
        }

        ColumnLayout {
            visible: view.recent.length > 0
            Layout.fillWidth: true
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                SectionTitle { text: qsTr("Recent Searches") }
                Item { Layout.fillWidth: true }
                PillButton { plain: true; text: qsTr("Clear"); onClicked: view.recentCleared() }
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: view.recent
                    PillButton { plain: true; height: 32; icon: "clock"; text: modelData; onClicked: view.recentPicked(modelData) }
                }
            }
        }

        // Loading and failure
        PageSkeleton { visible: !view.page || (!!view.page.loading && !view.sections.length); Layout.fillWidth: true; kind: "editorial"; tile: view.tile; big: view.hero }
        ColumnLayout {
            visible: !!(view.page && view.page.failed)
            spacing: 12
            Text { text: qsTr("This page could not be loaded right now."); font.family: Theme.fontFamily; font.pixelSize: 15; color: Theme.textSecondary }
            PillButton { text: qsTr("Try Again"); onClicked: view.retry() }
        }

        Repeater {
            model: view.sections
            ColumnLayout {
                id: section
                readonly property var sec: modelData
                readonly property bool grid: sec.layout === "bricks" || (view.single && sec.layout !== "tracks")
                Layout.fillWidth: true
                spacing: 12
                // Fill a shelf once it comes near the screen; its height is known beforehand
                property bool filled: view.single
                readonly property bool near: y < view.contentY + view.height * 1.6
                onNearChanged: if (near) filled = true
                Component.onCompleted: if (near) filled = true

                SectionTitle {
                    visible: text.length > 0 && text !== (view.heading || view.page.title)
                    text: section.sec.title
                    link: section.sec.moreUrl.length > 0
                    onClicked: view.openLink(section.sec.moreUrl)
                }

                // Songs: four rows per column, scrolled sideways
                HorizontalShelf {
                    id: songRow
                    open: section.filled
                    visible: section.sec.layout === "tracks" && !view.single
                    Layout.fillWidth: true
                    Layout.rightMargin: -36
                    shelfHeight: 4 * 54
                    Grid {
                        rows: 4
                        flow: Grid.TopToBottom
                        columnSpacing: 20
                        Repeater {
                            model: section.filled && section.sec.layout === "tracks" && !view.single ? section.sec.tracks : []
                            ShelfSlot {
                                host: songRow
                                column: Math.floor(index / 4)
                                cell: view.hero
                                height: 54
                                sourceComponent: TrackTile {
                                    track: modelData
                                    currentTrackId: view.currentTrackId
                                    isPlaying: view.isPlaying
                                    onPlayed: view.playTrackList(section.sec.tracks, index, false)
                                    onMenuRequested: function(gx, gy) { view.openTrackMenu(modelData, gx, gy) }
                                }
                            }
                        }
                    }
                }
                ColumnLayout {
                    visible: section.sec.layout === "tracks" && view.single
                    Layout.fillWidth: true
                    spacing: 0
                    Repeater {
                        model: section.sec.layout === "tracks" && view.single ? section.sec.tracks : []
                        TrackTile {
                            Layout.fillWidth: true
                            track: modelData
                            rank: index + 1
                            currentTrackId: view.currentTrackId
                            isPlaying: view.isPlaying
                            onPlayed: view.playTrackList(section.sec.tracks, index, false)
                            onMenuRequested: function(gx, gy) { view.openTrackMenu(modelData, gx, gy) }
                        }
                    }
                }

                HorizontalShelf {
                    id: cardRow
                    open: section.filled
                    visible: !section.grid && section.sec.layout !== "tracks"
                    Layout.fillWidth: true
                    Layout.rightMargin: -36
                    shelfHeight: section.sec.layout === "hero" ? view.hero * 0.5635 + 72
                               : section.sec.layout === "wide" ? 2 * 104 + 12 : view.tile + 50
                    Repeater {
                        model: section.filled && !section.grid && section.sec.layout === "square" ? section.sec.items : []
                        ShelfSlot {
                            host: cardRow
                            column: index
                            cell: view.tile
                            sourceComponent: AlbumCard {
                                cardWidth: view.tile
                                albumData: modelData
                                playable: modelData.kind !== "page" && modelData.kind !== "artist"
                                onClicked: view.openItem(modelData)
                                onPlayClicked: view.playItem(modelData)
                                onMenuRequested: function(_, gx, gy) { view.openItemMenu(modelData, gx, gy) }
                            }
                        }
                    }
                    Repeater {
                        model: section.filled && !section.grid && section.sec.layout === "hero" ? section.sec.items : []
                        ShelfSlot { host: cardRow; column: index; cell: view.hero; sourceComponent: HeroCard { item: modelData; onClicked: view.openItem(modelData) } }
                    }
                    Grid {
                        visible: section.sec.layout === "wide"
                        rows: 2
                        flow: Grid.TopToBottom
                        columnSpacing: 20
                        rowSpacing: 12
                        Repeater {
                            model: section.filled && !section.grid && section.sec.layout === "wide" ? section.sec.items : []
                            ShelfSlot { host: cardRow; column: Math.floor(index / 2); cell: view.hero; height: 104; sourceComponent: WideCard { item: modelData; onClicked: view.openItem(modelData) } }
                        }
                    }
                }

                Flow {
                    visible: section.grid
                    Layout.fillWidth: true
                    spacing: section.sec.layout === "bricks" ? 18 : 20
                    Repeater {
                        model: section.grid && section.sec.layout === "bricks" ? section.sec.items : []
                        BrickCard { width: view.brick; item: modelData; onClicked: view.openItem(modelData) }
                    }
                    Repeater {
                        model: section.grid && section.sec.layout !== "bricks" ? section.sec.items : []
                        AlbumCard {
                            cardWidth: view.tile
                            albumData: modelData
                            playable: modelData.kind !== "page" && modelData.kind !== "artist"
                            onClicked: view.openItem(modelData)
                            onPlayClicked: view.playItem(modelData)
                            onMenuRequested: function(_, gx, gy) { view.openItemMenu(modelData, gx, gy) }
                        }
                    }
                }
            }
        }
    }

    component Cover: Item {
        id: cover
        property string source: ""
        property real radius: 10
        property color base: Theme.bgSurface2
        property bool lit: false
        Rectangle { anchors.fill: parent; radius: cover.radius; color: cover.base }
        RoundedImage { anchors.fill: parent; radius: cover.radius; source: cover.source }
        Rectangle { anchors.fill: parent; radius: cover.radius; color: Qt.rgba(0, 0, 0, cover.lit ? 0.14 : 0); border.width: 1; border.color: Theme.hairline }
    }

    component HeroCard: Item {
        id: heroCard
        property var item: ({})
        signal clicked()
        height: width * 0.5635 + 72
        Column {
            width: parent.width
            Text { width: parent.width; text: heroCard.item.heading; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.textSecondary; elide: Text.ElideRight }
            Text { width: parent.width; text: heroCard.item.title; font.family: Theme.fontDisplay; font.pixelSize: 17; color: Theme.textPrimary; elide: Text.ElideRight; topPadding: 2 }
            Text { width: parent.width; height: 27; text: heroCard.item.subtitle; font.family: Theme.fontDisplay; font.pixelSize: 15; color: Theme.textSecondary; elide: Text.ElideRight }
        }
        Cover {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: width * 0.5635
            source: heroCard.item.artworkUrl
            base: heroCard.item.palette[0]
            lit: heroArea.containsMouse
        }
        MouseArea { id: heroArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: heroCard.clicked() }
    }

    component WideCard: Rectangle {
        id: wideCard
        property var item: ({})
        signal clicked()
        height: 104
        radius: 10
        color: wideArea.containsMouse ? Theme.bgHover : "transparent"
        Cover { id: wideCover; width: 96; height: 96; anchors.verticalCenter: parent.verticalCenter; x: 4; source: wideCard.item.artworkUrl; base: wideCard.item.palette[0] }
        Column {
            anchors { left: wideCover.right; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 10 }
            spacing: 2
            Text { width: parent.width; text: wideCard.item.heading; visible: text.length > 0; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.textSecondary; elide: Text.ElideRight }
            Text { width: parent.width; text: wideCard.item.title; font.family: Theme.fontFamily; font.pixelSize: 14; color: Theme.textPrimary; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
            Text { width: parent.width; text: wideCard.item.subtitle; visible: text.length > 0; font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
        }
        MouseArea { id: wideArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: wideCard.clicked() }
    }

    component BrickCard: Item {
        id: brickCard
        property var item: ({})
        signal clicked()
        height: width * 0.5635
        scale: brickArea.pressed ? 0.98 : 1
        Behavior on scale { NumberAnimation { duration: 110 } }
        Cover { anchors.fill: parent; source: brickCard.item.artworkUrl; base: brickCard.item.palette[0]; lit: brickArea.containsMouse }
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: parent.height * 0.55
            bottomLeftRadius: 10; bottomRightRadius: 10
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.5) }
            }
        }
        Text {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
            text: brickCard.item.title
            font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
            color: "#FFFFFF"
            wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
        }
        MouseArea { id: brickArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: brickCard.clicked() }
    }
}
