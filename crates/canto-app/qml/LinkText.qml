import QtQuick

// Text that underlines under the pointer and can be clicked; only the words react, not the empty space
Text {
    id: label
    property bool link: true
    readonly property bool hovered: area.containsMouse
    signal activated()

    textFormat: Text.PlainText
    font.family: Theme.fontFamily
    font.underline: hovered
    elide: Text.ElideRight
    Accessible.role: link ? Accessible.Link : Accessible.StaticText
    Accessible.name: text
    Accessible.onPressAction: if (link) label.activated()

    MouseArea {
        id: area
        enabled: label.link && label.text.length > 0
        x: label.horizontalAlignment === Text.AlignHCenter ? (label.width - width) / 2 : label.leftPadding
        width: Math.min(label.width, label.contentWidth)
        height: label.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: label.activated()
    }
}
