import QtQuick

// Small search field over a list
Rectangle {
    id: field
    property alias text: input.text
    property color textColor: Theme.textPrimary
    property color fill: Theme.bgSurface2
    implicitWidth: 190; implicitHeight: 28
    radius: 14
    color: fill
    border.width: input.activeFocus ? 1 : 0; border.color: Theme.alpha(textColor, 0.5)
    SfIcon { id: lens; anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } width: 13; height: 13; name: "search"; color: Theme.alpha(field.textColor, 0.6) }
    TextInput {
        id: input
        anchors { left: lens.right; right: wipe.left; leftMargin: 7; rightMargin: 4; verticalCenter: parent.verticalCenter }
        clip: true; selectByMouse: true; maximumLength: 80
        font.family: Theme.fontFamily; font.pixelSize: 13; color: field.textColor
        Accessible.name: hint.text
        Keys.onEscapePressed: { text = ""; focus = false }
        Text { id: hint; visible: !input.text; text: qsTr("Search in this list"); font: input.font; color: Theme.alpha(field.textColor, 0.5) }
    }
    IconButton { id: wipe; anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } visible: input.text.length > 0; width: 20; height: 20; icon: "close"; iconSize: 9; iconColor: field.textColor; label: qsTr("Clear search"); onClicked: input.text = "" }
}
