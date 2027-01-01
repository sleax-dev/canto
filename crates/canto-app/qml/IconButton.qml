import QtQuick

// Round icon button: toolbar, player and page actions
Rectangle {
    id: btn
    property string icon: ""
    property real iconSize: Math.round(width * 0.46)
    property color iconColor: Theme.textPrimary
    property color fill: "transparent"
    property color hoverFill: Theme.bgHover
    property alias containsMouse: area.containsMouse
    property string label: ""
    signal clicked(real gx, real gy)

    implicitWidth: 32
    implicitHeight: 32
    radius: height / 2
    color: area.containsMouse && enabled ? hoverFill : fill
    // Dim only what is switched off itself, not everything while a menu or dialog locks the page
    property bool off: false
    onEnabledChanged: if (!parent || parent.enabled) off = !enabled
    Component.onCompleted: off = !enabled && !!parent && parent.enabled
    opacity: off ? 0.35 : 1
    scale: area.pressed ? 0.92 : 1.0
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: 110 } }

    Accessible.role: Accessible.Button
    Accessible.name: btn.label
    Accessible.onPressAction: { var p = btn.mapToItem(null, width / 2, height / 2); btn.clicked(p.x, p.y) }

    SfIcon {
        id: glyph
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: btn.icon === "play" ? btn.iconSize * 0.06 : 0
        width: btn.iconSize; height: btn.iconSize
        name: btn.icon
        color: btn.iconColor
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: btn.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: function(m) {
            glyph.bounce()
            var p = mapToItem(null, m.x, m.y) // menus open at the pointer
            btn.clicked(p.x, p.y)
        }
    }
}
