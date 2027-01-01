import QtQuick

// Round portrait with the name under it
Item {
    id: card
    property var artist: ({})
    signal clicked()
    height: width + 30
    scale: area.pressed ? 0.98 : 1
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

    Rectangle { width: card.width; height: width; radius: width / 2; color: Theme.bgSurface2; Loader { anchors.centerIn: parent; width: parent.width * 0.3; height: width; active: portrait.status !== Image.Ready; sourceComponent: SfIcon { name: "user"; color: Theme.textTertiary } } }
    RoundedImage { id: portrait; width: card.width; height: width; radius: width / 2; source: card.artist.artworkUrl || "" }
    Rectangle { width: card.width; height: width; radius: width / 2; color: Qt.rgba(0, 0, 0, area.containsMouse ? 0.18 : 0); border.width: 1; border.color: Theme.hairline }
    Text { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } horizontalAlignment: Text.AlignHCenter; text: card.artist.name || ""; font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary; elide: Text.ElideRight }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.clicked() }
}
