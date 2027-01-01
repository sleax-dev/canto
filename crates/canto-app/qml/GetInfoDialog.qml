import QtQuick
import QtQuick.Layouts

Item {
    id: infoOverlay
    property bool open: false
    property var track: ({})
    property int activeTab: 0 // 0 = details, 1 = file and audio, 2 = credits
    property var credits: ({})
    signal creditsRequested(string songId)
    readonly property bool fromApple: track.source !== "local" && !!track.appleId

    property string draftTitle: ""
    property string draftArtist: ""
    property string draftAlbum: ""
    property string draftGenre: ""
    property string draftYear: ""

    readonly property bool inputFocused: fTitle.activeFocus || fArtist.activeFocus
                                         || fAlbum.activeFocus || fGenre.activeFocus || fYear.activeFocus

    signal closeRequested()
    signal saveMetadata(var patch)

    onOpenChanged: {
        if (open && track) {
            draftTitle = track.title || ""
            draftArtist = track.artist || ""
            draftAlbum = track.album || ""
            draftGenre = track.genre || ""
            draftYear = track.year ? String(track.year) : ""
            activeTab = fromApple ? 2 : 0
            if (fromApple) creditsRequested(track.appleId)
        }
    }

    visible: opacity > 0.01
    enabled: open // no second click while fading out
    opacity: open ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        MouseArea { anchors.fill: parent }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(540, parent.width - 48)
        height: Math.min(480, parent.height - 64)
        radius: 18
        color: "transparent"
        scale: infoOverlay.open ? 1.0 : 0.96
        Behavior on scale { SpringAnimation { spring: 5.0; damping: 0.85 } }

        DialogSurface {}

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 16

            // Header with Artwork + Track Summary
            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Rectangle {
                    width: 64; height: 64; radius: 10; clip: true
                    color: Theme.bgSurface2
                    border.width: 1; border.color: Theme.hairline
                    Image {
                        anchors.fill: parent
                        source: infoOverlay.track.artworkUrl || ""
                        fillMode: Image.PreserveAspectCrop
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Text {
                        Layout.fillWidth: true
                        text: infoOverlay.track.title || qsTr("Song Info")
                        font.family: Theme.fontFamily
                        font.pixelSize: 17
                        font.weight: Font.Bold
                        color: Theme.textPrimary
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: (infoOverlay.track.artist || qsTr("Unknown Artist")) + (infoOverlay.track.album ? (" — " + infoOverlay.track.album) : "")
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        color: Theme.textSecondary
                        elide: Text.ElideRight
                    }
                    RowLayout {
                        spacing: 6
                        Rectangle {
                            visible: !!(infoOverlay.track.qualityBadge)
                            height: 18
                            width: qbTxt.implicitWidth + 10
                            radius: 4
                            color: infoOverlay.track.isHiRes ? Theme.hiResBg : Theme.badgeBg
                            Text {
                                id: qbTxt
                                anchors.centerIn: parent
                                text: infoOverlay.track.qualityBadge || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: infoOverlay.track.isHiRes ? Theme.hiResFg : Theme.badgeFg
                            }
                        }
                        Text {
                            text: Theme.formatTime(infoOverlay.track.durationMs || 0)
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.features: ({ "tnum": 1 })
                            color: Theme.textTertiary
                        }
                    }
                }
            }

            // Segmented tabs: Ayrıntılar / Dosya & Ses
            Rectangle {
                Layout.fillWidth: true
                height: 30
                radius: 15
                color: Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.07)
                border.width: 0
                border.color: Theme.hairline
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 2
                    spacing: 2
                    Repeater {
                        model: infoOverlay.fromApple ? [[2, qsTr("Credits")], [1, qsTr("Details")]] : [[0, qsTr("Edit Tags")], [1, qsTr("File and Audio")]]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 13
                            color: infoOverlay.activeTab === modelData[0] ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.24) : "#FFFFFF") : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: modelData[1]
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: infoOverlay.activeTab === modelData[0] ? Font.DemiBold : Font.Medium
                                color: infoOverlay.activeTab === modelData[0] ? Theme.textPrimary : Theme.textSecondary
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: infoOverlay.activeTab = modelData[0] }
                        }
                    }
                }
            }

            // Tab 0: Editable Metadata Form
            GridLayout {
                visible: infoOverlay.activeTab === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 2
                columnSpacing: 14
                rowSpacing: 10

                Text { text: qsTr("Song"); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; Layout.alignment: Qt.AlignRight }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 8; color: Theme.fieldBg; border.width: 1
                    border.color: fTitle.activeFocus ? Theme.controlTint : Theme.hairline
                    TextInput {
                        id: fTitle; anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary
                        text: infoOverlay.draftTitle; onTextChanged: infoOverlay.draftTitle = text
                    }
                }

                Text { text: qsTr("Artist"); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; Layout.alignment: Qt.AlignRight }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 8; color: Theme.fieldBg; border.width: 1
                    border.color: fArtist.activeFocus ? Theme.controlTint : Theme.hairline
                    TextInput {
                        id: fArtist; anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary
                        text: infoOverlay.draftArtist; onTextChanged: infoOverlay.draftArtist = text
                    }
                }

                Text { text: qsTr("Album"); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; Layout.alignment: Qt.AlignRight }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 8; color: Theme.fieldBg; border.width: 1
                    border.color: fAlbum.activeFocus ? Theme.controlTint : Theme.hairline
                    TextInput {
                        id: fAlbum; anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary
                        text: infoOverlay.draftAlbum; onTextChanged: infoOverlay.draftAlbum = text
                    }
                }

                Text { text: qsTr("Genre"); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; Layout.alignment: Qt.AlignRight }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 8; color: Theme.fieldBg; border.width: 1
                    border.color: fGenre.activeFocus ? Theme.controlTint : Theme.hairline
                    TextInput {
                        id: fGenre; anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary
                        text: infoOverlay.draftGenre; onTextChanged: infoOverlay.draftGenre = text
                    }
                }

                Text { text: qsTr("Year"); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; Layout.alignment: Qt.AlignRight }
                Rectangle {
                    Layout.preferredWidth: 110; Layout.preferredHeight: 34; radius: 8; color: Theme.fieldBg; border.width: 1
                    border.color: fYear.activeFocus ? Theme.controlTint : Theme.hairline
                    TextInput {
                        id: fYear; anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary
                        text: infoOverlay.draftYear; onTextChanged: infoOverlay.draftYear = text
                    }
                }

                Item { Layout.columnSpan: 2; Layout.fillHeight: true }
            }

            // Who sang, wrote and produced it
            SmoothFlickable {
                id: people
                visible: infoOverlay.activeTab === 2
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentHeight: groups.implicitHeight
                readonly property bool mine: infoOverlay.credits.id === infoOverlay.track.appleId
                readonly property var list: mine ? infoOverlay.credits.groups || [] : []
                Column {
                    id: groups
                    width: people.width - 10
                    spacing: 16
                    Text {
                        visible: !people.list.length
                        text: !people.mine || infoOverlay.credits.loading ? qsTr("Loading…") : qsTr("Apple has no credits for this song.")
                        font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textSecondary
                    }
                    Repeater {
                        model: people.list
                        Column {
                            width: groups.width
                            spacing: 8
                            Text { text: modelData.title; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.textTertiary }
                            Grid {
                                id: cells
                                width: parent.width
                                columns: 2
                                columnSpacing: 12; rowSpacing: 10
                                Repeater {
                                    model: modelData.people
                                    Row {
                                        width: (cells.width - 12) / 2
                                        spacing: 10
                                        Avatar { width: 34; source: modelData.artworkUrl || ""; name: modelData.name }
                                        Column {
                                            width: parent.width - 44
                                            anchors.verticalCenter: parent.verticalCenter
                                            Text { width: parent.width; text: modelData.name; font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary; elide: Text.ElideRight }
                                            Text { width: parent.width; text: modelData.roles; font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.textSecondary; elide: Text.ElideRight }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Tab 1: File & Audio Spec Sheet
            ColumnLayout {
                visible: infoOverlay.activeTab === 1
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                Repeater {
                    model: infoOverlay.fromApple ? [
                        { k: qsTr("Album"), v: infoOverlay.track.album || "—" },
                        { k: qsTr("Genre"), v: infoOverlay.track.genre || "—" },
                        { k: qsTr("Year"), v: infoOverlay.track.year || "—" },
                        { k: qsTr("Time"), v: Theme.formatTime(infoOverlay.track.durationMs || 0) },
                        { k: qsTr("Audio Quality"), v: infoOverlay.track.qualityBadge || qsTr("Standard") }
                    ] : [
                        { k: qsTr("Audio Quality"), v: infoOverlay.track.qualityBadge || qsTr("Standard") },
                        { k: qsTr("Time"), v: Theme.formatTime(infoOverlay.track.durationMs || 0) },
                        { k: qsTr("Track / Disc"), v: (infoOverlay.track.trackNumber || 1) + " / " + (infoOverlay.track.discNumber || 1) },
                        { k: qsTr("Location"), v: infoOverlay.track.filePath || "—" }
                    ]
                    delegate: RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Text {
                            Layout.preferredWidth: 110
                            horizontalAlignment: Text.AlignRight
                            text: modelData.k
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.textTertiary
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.v
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.textPrimary
                            wrapMode: Text.WrapAnywhere
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            // Footer
            RowLayout {
                Layout.fillWidth: true
                Text {
                    visible: !!infoOverlay.track.filePath && infoOverlay.activeTab === 0
                    text: qsTr("Saved inside the file itself, for when its title or artist is wrong.")
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textTertiary
                }
                Item { Layout.fillWidth: true }

                Rectangle {
                    height: 34; width: 88; radius: 9; color: Theme.bgSurface2
                    Text { anchors.centerIn: parent; text: qsTr("Close"); font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium; color: Theme.textSecondary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: infoOverlay.closeRequested() }
                }

                Rectangle {
                    visible: !!(infoOverlay.track.id) && infoOverlay.activeTab === 0
                    height: 34; width: 112; radius: 9
                    color: Theme.alpha(Theme.solidButton, saveInfA.containsMouse ? 0.86 : 1)
                    Text { anchors.centerIn: parent; text: qsTr("Save"); font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.solidButtonText }
                    MouseArea {
                        id: saveInfA
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            infoOverlay.saveMetadata({
                                trackId: infoOverlay.track.id,
                                title: infoOverlay.draftTitle,
                                artist: infoOverlay.draftArtist,
                                album: infoOverlay.draftAlbum,
                                genre: infoOverlay.draftGenre,
                                year: parseInt(infoOverlay.draftYear) || 0
                            })
                            infoOverlay.closeRequested()
                        }
                    }
                }
            }
        }
    }
}
