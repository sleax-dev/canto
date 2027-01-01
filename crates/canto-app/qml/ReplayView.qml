import QtQuick
import QtQuick.Layouts

// What was listened to: a month, a year or everything, counted on this computer only
SmoothFlickable {
    id: view
    property var summary: ({})
    property string currentTrackId: ""
    property bool isPlaying: false
    signal periodRequested(string period)
    signal playTrackList(var list, int startIndex, bool shuffle)
    signal openTrackMenu(var track, real gx, real gy)
    signal forgetRequested()

    property string kind: "month" // "month" | "year" | "all"
    property int back: 0 // how many months or years ago
    readonly property var day: { var d = new Date(); return kind === "month" ? new Date(d.getFullYear(), d.getMonth() - back, 1) : new Date(d.getFullYear() - back, 0, 1) }
    readonly property string period: kind === "all" ? "" : kind === "year" ? String(day.getFullYear()) : Qt.formatDate(day, "yyyy-MM")
    function ask() { if (visible) periodRequested(period) }
    onPeriodChanged: ask()
    onVisibleChanged: ask()

    readonly property bool empty: !summary.plays
    readonly property var songs: (summary.topSongs || []).map(function(x) { return x.track })
    readonly property real tile: Theme.tileWidth(width, width > 1150 ? 6 : 5, 20, 140, 210)
    contentHeight: col.y + col.implicitHeight + 72

    // Every slot of the period, also the silent ones
    readonly property var bars: {
        var found = {}, out = [], i
        ;(summary.bars || []).forEach(function(b) { found[b.at] = b.minutes })
        if (kind === "all") return (summary.bars || []).map(function(b) { return { label: b.at, minutes: b.minutes } })
        if (kind === "year") for (i = 0; i < 12; i++) out.push({ label: Qt.locale().standaloneMonthName(i, Locale.ShortFormat), minutes: found[period + "-" + ("0" + (i + 1)).slice(-2)] || 0 })
        else for (i = 1; i <= new Date(day.getFullYear(), day.getMonth() + 1, 0).getDate(); i++) out.push({ label: i % 5 === 0 || i === 1 ? String(i) : "", minutes: found[period + "-" + ("0" + i).slice(-2)] || 0 })
        return out
    }
    readonly property real tallest: Math.max(1, Math.max.apply(null, bars.map(function(b) { return b.minutes }).concat([1])))

    ColumnLayout {
        id: col
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 24; leftMargin: 36; rightMargin: 36 }
        spacing: 28

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Text { Layout.fillWidth: true; text: qsTr("Listening Summary"); font.family: Theme.fontDisplay; font.pixelSize: 32; font.weight: Font.Bold; font.letterSpacing: -0.6; color: Theme.textPrimary; elide: Text.ElideRight }
            Segments { options: [["month", qsTr("Month")], ["year", qsTr("Year")], ["all", qsTr("All Time")]]; value: view.kind; onPicked: function(v) { view.back = 0; view.kind = v } }
        }
        RowLayout {
            visible: view.kind !== "all"
            Layout.fillWidth: true
            Layout.topMargin: -12
            spacing: 8
            IconButton { implicitWidth: 28; implicitHeight: 28; icon: "chevron-left"; iconSize: 13; label: qsTr("Earlier"); fill: Theme.bgSurface1; onClicked: view.back++ }
            Text { text: view.kind === "year" ? view.period : Qt.locale().standaloneMonthName(view.day.getMonth()) + " " + view.day.getFullYear(); font.family: Theme.fontFamily; font.pixelSize: 15; font.weight: Font.DemiBold; color: Theme.textPrimary }
            IconButton { implicitWidth: 28; implicitHeight: 28; icon: "chevron-right"; iconSize: 13; label: qsTr("Later"); enabled: view.back > 0; fill: Theme.bgSurface1; onClicked: view.back-- }
        }

        Column {
            visible: view.empty
            Layout.fillWidth: true
            Layout.topMargin: 60
            spacing: 10
            SfIcon { anchors.horizontalCenter: parent.horizontalCenter; width: 40; height: 40; name: "chart"; color: Theme.textTertiary }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: qsTr("Nothing heard in this time"); font.family: Theme.fontFamily; font.pixelSize: 17; font.weight: Font.DemiBold; color: Theme.textPrimary }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: qsTr("Play some music in Canto and it is counted here. Nothing of it leaves this computer."); font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textSecondary }
        }

        RowLayout {
            visible: !view.empty
            Layout.fillWidth: true
            spacing: 14
            Figure { number: view.summary.minutes || 0; words: qsTr("minutes") }
            Figure { number: view.summary.songs || 0; words: qsTr("songs") }
            Figure { number: view.summary.artists || 0; words: qsTr("artists") }
            Figure { number: view.summary.streak || 0; words: qsTr("days in a row") }
        }

        Row {
            id: chart
            visible: !view.empty && view.bars.length > 1
            Layout.fillWidth: true
            Layout.preferredHeight: 150
            spacing: view.kind === "month" ? 4 : 10
            Repeater {
                model: view.bars
                Item {
                    width: (chart.width - (view.bars.length - 1) * chart.spacing) / view.bars.length; height: 150
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: label.top; bottomMargin: 6 }
                        height: Math.max(3, 110 * modelData.minutes / view.tallest)
                        radius: Math.min(5, width / 2)
                        color: modelData.minutes ? Theme.iconTint : Theme.bgSurface2
                        opacity: over.containsMouse ? 1 : 0.85
                        Behavior on height { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                        Text { visible: over.containsMouse && modelData.minutes > 0; anchors { bottom: parent.top; bottomMargin: 3; horizontalCenter: parent.horizontalCenter } text: modelData.minutes; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.textPrimary }
                    }
                    Text { id: label; anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } height: 14; text: modelData.label; font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textTertiary }
                    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true }
                }
            }
        }

        ColumnLayout {
            visible: !view.empty
            Layout.fillWidth: true
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                SectionTitle { text: qsTr("Your Top Songs") }
                Item { Layout.fillWidth: true }
                PillButton { plain: true; icon: "play"; text: qsTr("Play All"); onClicked: view.playTrackList(view.songs, 0, false) }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: view.width >= 940 ? 2 : 1
                columnSpacing: 24; rowSpacing: 0
                Repeater {
                    model: (view.summary.topSongs || []).slice(0, 10)
                    RowLayout {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        spacing: 8
                        TrackTile { Layout.fillWidth: true; rank: index + 1; track: modelData.track; currentTrackId: view.currentTrackId; isPlaying: view.isPlaying; onPlayed: view.playTrackList(view.songs, index, false); onMenuRequested: function(gx, gy) { view.openTrackMenu(modelData.track, gx, gy) } }
                        Text { Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight; text: qsTr("%n play(s)", "", modelData.plays); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary }
                    }
                }
            }
        }
        Top { title: qsTr("Your Top Artists"); list: view.summary.topArtists || []; person: true }
        Top { title: qsTr("Your Top Albums"); list: view.summary.topAlbums || [] }

        RowLayout {
            visible: !view.empty
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: qsTr("Counted on this computer only."); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textTertiary }
            PillButton { plain: true; text: qsTr("Delete History…"); onClicked: view.forgetRequested() }
        }
    }

    component Figure: Rectangle {
        property int number: 0
        property string words: ""
        Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: 104
        radius: 14
        color: Theme.bgSurface1
        border.width: 1; border.color: Theme.hairline
        Column {
            anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
            Text { text: Number(parent.parent.number).toLocaleString(Qt.locale(), "f", 0); font.family: Theme.fontDisplay; font.pixelSize: 36; font.weight: Font.Bold; font.letterSpacing: -1; color: Theme.textPrimary }
            Text { text: parent.parent.words; font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textSecondary }
        }
    }
    component Top: ColumnLayout {
        id: top
        property string title: ""
        property var list: []
        property bool person: false
        visible: list.length > 0
        Layout.fillWidth: true
        spacing: 12
        SectionTitle { text: top.title }
        HorizontalShelf {
            Layout.fillWidth: true
            Layout.rightMargin: -36
            shelfHeight: view.tile + 48
            Repeater {
                model: top.list
                Item {
                    width: view.tile; height: view.tile + 48
                    RoundedImage { width: view.tile; height: width; radius: top.person ? width / 2 : 8; source: modelData.track.artworkUrl || "" }
                    Rectangle { width: view.tile; height: width; radius: top.person ? width / 2 : 8; color: Qt.rgba(0, 0, 0, tap.containsMouse ? 0.24 : 0) }
                    Text { y: view.tile + 7; width: parent.width; horizontalAlignment: top.person ? Text.AlignHCenter : Text.AlignLeft; text: top.person ? modelData.track.artist : modelData.track.album; font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary; elide: Text.ElideRight }
                    Text { y: view.tile + 25; width: parent.width; horizontalAlignment: top.person ? Text.AlignHCenter : Text.AlignLeft; text: qsTr("%n minute(s)", "", modelData.minutes); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary }
                    MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: top.person ? Nav.artistRequested(modelData.track) : Nav.albumRequested(modelData.track) }
                }
            }
        }
    }
}
