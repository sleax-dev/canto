import QtQuick

Rectangle {
    property color fg: Theme.textSecondary
    implicitWidth: 13
    implicitHeight: 13
    radius: 3
    color: Theme.alpha(fg, 0.22)
    Accessible.name: "Explicit"
    Text { anchors.centerIn: parent; text: "E"; font.family: Theme.fontFamily; font.pixelSize: 9; font.weight: Font.Bold; color: parent.fg }
}
