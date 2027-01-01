import QtQuick

// Shelf heading; shows Apple's chevron and becomes a link when there is a page behind it
Item {
    id: root
    property string text: ""
    property bool link: false
    signal clicked()

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Row {
        id: row
        spacing: 4
        Text {
            text: root.text
            font.family: Theme.fontDisplay
            font.pixelSize: 18
            font.weight: Font.Bold
            font.letterSpacing: -0.2
            color: Theme.textPrimary
        }
        SfIcon {
            visible: root.link
            anchors.verticalCenter: parent.verticalCenter
            width: 13; height: 13
            name: "chevron-right"
            strokeWidth: 2.6
            color: area.containsMouse ? Theme.textPrimary : Theme.textTertiary
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.link
        hoverEnabled: true
        cursorShape: root.link ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
