import QtQuick

// Tall "Top Picks" card: the cover melts into its own background color, text sits on that color
Item {
    id: pick
    property string eyebrow: ""
    property var cardData: ({})
    property real cardWidth: 220
    readonly property var pal: cardData.palette && cardData.palette.length >= 3 ? cardData.palette : ["#3A3A3F", "#C9C9CE", "#FFFFFF"]
    readonly property color base: pal[0]
    readonly property color ink: pal[2]
    readonly property bool hovered: area.containsMouse || play.containsMouse || more.containsMouse
    onHoveredChanged: Nav.hover(cardData, hovered)
    signal clicked()
    signal playClicked()
    signal menuRequested(real gx, real gy)

    width: cardWidth
    height: Math.round(cardWidth * 4 / 3)
    scale: area.pressed ? 0.98 : 1.0
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

    Rectangle { anchors.fill: parent; radius: 12; color: pick.base }
    RoundedImage {
        width: pick.width; height: pick.width
        radiusTop: 12; radiusBottom: 0
        source: pick.cardData.artworkUrl || ""
    }
    Rectangle {
        y: pick.width * 0.62
        width: parent.width
        height: pick.width * 0.38 + 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.alpha(pick.base, 0) }
            GradientStop { position: 1.0; color: pick.base }
        }
    }
    Column {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14 }
        spacing: 1
        Text { width: parent.width; visible: text.length > 0; text: pick.eyebrow; font.family: Theme.fontFamily; font.pixelSize: 11; color: Theme.alpha(pick.ink, 0.78); elide: Text.ElideRight }
        Text { width: parent.width; text: pick.cardData.title || pick.cardData.name || ""; font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold; color: pick.ink; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
        Text { width: parent.width; visible: text.length > 0; text: pick.cardData.artist || pick.cardData.description || pick.cardData.subtitle || ""; font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.alpha(pick.ink, 0.86); wrapMode: Text.WordWrap; maximumLineCount: pick.cardData.artist ? 1 : 2; elide: Text.ElideRight }
    }
    Rectangle { anchors.fill: parent; radius: 12; color: Qt.rgba(0, 0, 0, pick.hovered ? 0.12 : 0); border.width: 1; border.color: Theme.hairline; Behavior on color { ColorAnimation { duration: 140 } } }

    // Above the text, so they never cover it
    IconButton {
        id: play
        anchors { left: parent.left; top: parent.top; margins: 10 }
        opacity: pick.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        icon: "play"; iconSize: 16; iconColor: "#FFFFFF"; label: qsTr("Play")
        fill: Qt.rgba(0.12, 0.12, 0.13, 0.72); hoverFill: Qt.rgba(0.30, 0.30, 0.32, 0.92)
        onClicked: pick.playClicked()
    }
    IconButton {
        id: more
        anchors { right: parent.right; top: parent.top; margins: 10 }
        opacity: pick.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        icon: "more"; iconSize: 17; iconColor: "#FFFFFF"; label: qsTr("More")
        fill: Qt.rgba(0.12, 0.12, 0.13, 0.72); hoverFill: Qt.rgba(0.30, 0.30, 0.32, 0.92)
        onClicked: function(gx, gy) { pick.menuRequested(gx, gy) }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(m) {
            if (m.button === Qt.RightButton) { var p = mapToItem(null, m.x, m.y); pick.menuRequested(p.x, p.y) }
            else pick.clicked()
        }
    }
}
