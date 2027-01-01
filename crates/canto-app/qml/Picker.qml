import QtQuick
import QtQuick.Controls.Basic

// A list to choose from, looking like every other menu of the app
Rectangle {
    id: pick
    property var options: [] // [[value, label]]
    property string value: ""
    property color textColor: Theme.textPrimary
    property color fill: Theme.bgSurface2
    signal picked(string value)
    implicitWidth: 148; implicitHeight: 28
    radius: 14
    color: area.containsMouse && enabled ? Qt.tint(fill, Theme.bgHover) : fill
    opacity: enabled ? 1 : 0.5
    Accessible.role: Accessible.ComboBox
    Accessible.name: shown.text
    Text {
        id: shown
        anchors { left: parent.left; right: arrows.left; leftMargin: 13; rightMargin: 6; verticalCenter: parent.verticalCenter }
        text: { var o = pick.options.find(function(x) { return x[0] === pick.value }); return o ? o[1] : pick.value }
        font.family: Theme.fontFamily; font.pixelSize: 13; color: pick.textColor; elide: Text.ElideRight
    }
    SfIcon { id: arrows; anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter } width: 11; height: 11; name: "chevron-updown"; strokeWidth: 2.6; color: pick.textColor; opacity: 0.65 }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: list.opened ? list.close() : list.open() }
    Popup {
        id: list
        y: pick.height + 4
        width: Math.max(pick.width, 168); x: pick.width - width
        padding: 5
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 110 } }
        exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 90 } }
        background: Rectangle { radius: 10; color: Theme.popupBg; border.width: 1; border.color: Theme.hairlineStrong }
        contentItem: Column {
            Repeater {
                model: pick.options
                Rectangle {
                    readonly property bool on: modelData[0] === pick.value
                    width: list.availableWidth; height: 28; radius: 6
                    color: choice.containsMouse ? Theme.popupHover : "transparent"
                    Text { anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter } text: modelData[1]; font.family: Theme.fontFamily; font.pixelSize: 13; font.weight: parent.on ? Font.DemiBold : Font.Normal; color: Theme.textPrimary }
                    Rectangle { visible: parent.on; anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter } width: 6; height: 6; radius: 3; color: Theme.controlTint }
                    MouseArea { id: choice; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { list.close(); pick.picked(modelData[0]) } }
                }
            }
        }
    }
}
