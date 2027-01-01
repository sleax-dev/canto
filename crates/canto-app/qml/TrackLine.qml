import QtQuick

// "Artist — Album" with both names clickable
Item {
    id: line
    property var track: ({})
    property bool showArtist: true
    property bool showAlbum: true
    property string prefix: ""
    property color color: Theme.textSecondary
    property real pixelSize: 12
    property bool centered: false
    readonly property bool hovered: artist.hovered || album.hovered
    readonly property bool both: showArtist && showAlbum && !!track.artist && !!track.album

    // Natural size from the texts alone: using the laid-out row here would chase its own tail
    implicitWidth: (prefix.length ? pre.implicitWidth : 0) + (showArtist ? artist.implicitWidth : 0) + (both ? dash.implicitWidth : 0) + (showAlbum ? album.implicitWidth : 0)
    implicitHeight: artist.implicitHeight

    Row {
        id: row
        x: line.centered ? Math.max(0, (line.width - width) / 2) : 0
        Text { id: pre; visible: text.length > 0; text: line.prefix; font: artist.font; color: line.color }
        LinkText {
            id: artist
            visible: line.showArtist
            // The artist keeps its room first, the album takes what is left
            width: visible ? Math.min(implicitWidth, line.width - (line.prefix.length ? pre.implicitWidth : 0)) : 0
            text: line.track.artist || ""
            color: line.color
            font.pixelSize: line.pixelSize
            onActivated: Nav.artistRequested(line.track)
        }
        Text { id: dash; visible: line.both && album.width > 8; text: " — "; font.family: Theme.fontFamily; font.pixelSize: line.pixelSize; color: line.color }
        LinkText {
            id: album
            visible: line.showAlbum && text.length > 0
            width: visible ? Math.max(0, Math.min(implicitWidth, line.width - (line.prefix.length ? pre.implicitWidth : 0) - artist.width - (line.both ? dash.implicitWidth : 0))) : 0
            text: line.track.album || ""
            color: line.color
            font.pixelSize: line.pixelSize
            onActivated: Nav.albumRequested(line.track)
        }
    }
}
