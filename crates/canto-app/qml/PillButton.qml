import QtQuick

// Text button: solid (black/white) for the main action, quiet for the rest
Rectangle {
    id: btn
    property string text: ""
    property string icon: ""
    property bool plain: false // the quiet kind, for everything but the main action
    property color fill: plain ? Theme.bgSurface2 : Theme.solidButton
    property color textColor: plain ? Theme.textPrimary : Theme.solidButtonText
    signal clicked()

    implicitWidth: Math.max(plain ? 72 : 96, row.implicitWidth + (plain ? 26 : 32))
    implicitHeight: plain ? 30 : 34
    radius: height / 2
    color: fill
    // Dim only what is switched off itself, not everything while a menu or dialog locks the page
    property bool off: false
    onEnabledChanged: if (!parent || parent.enabled) off = !enabled
    Component.onCompleted: off = !enabled && !!parent && parent.enabled
    opacity: off ? 0.45 : area.containsMouse ? 0.88 : 1
    scale: area.pressed ? 0.96 : 1.0
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Button
    Accessible.name: btn.text
    Accessible.onPressAction: btn.clicked()

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        SfIcon {
            id: glyph
            visible: btn.icon.length > 0
            anchors.verticalCenter: parent.verticalCenter
            width: 13; height: 13
            name: btn.icon
            color: btn.textColor
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: btn.text
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: btn.textColor
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { glyph.bounce(); btn.clicked() }
    }
}
