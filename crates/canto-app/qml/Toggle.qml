import QtQuick

// The switch of macOS: a flat capsule with a wide capsule inside, in the highlight color when on
Rectangle {
    id: toggle
    property bool checked: false
    signal toggled()

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    implicitWidth: 48; implicitHeight: 22
    width: 48; height: 22; radius: 11
    color: checked ? Theme.accent : Theme.dark ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(0, 0, 0, 0.13)
    opacity: enabled ? 1 : 0.5
    Behavior on color { ColorAnimation { duration: 200 } }
    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked
    Accessible.onPressAction: toggled()

    Rectangle {
        // One pixel of shade under the knob lifts it off the track
        x: knob.x; y: knob.y + 1; width: knob.width; height: knob.height; radius: height / 2
        color: Qt.rgba(0, 0, 0, 0.16)
    }
    Rectangle {
        id: knob
        // Widens under the finger and leans towards where it will go
        width: area.pressed ? 33 : 29; height: 18; radius: 9
        y: 2
        x: toggle.checked ? toggle.width - width - 2 : 2
        color: "#FFFFFF"
        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }
    MouseArea { id: area; anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: toggle.toggled() }
}
