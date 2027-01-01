import QtQuick

// One question, one main answer, one way out. Used for the welcome and the explicit-content notice.
Item {
    id: dlg
    property bool open: false
    property string icon: "music"
    property string title: ""
    property string body: ""
    property string primaryText: ""
    property string secondaryText: ""
    signal accepted()
    signal secondary()
    property Component guide: null // illustration between the text and the buttons

    visible: opacity > 0.01
    enabled: open // no second click while fading out
    opacity: open ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        MouseArea { anchors.fill: parent }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(dlg.guide ? 460 : 400, parent.width - 48)
        height: content.implicitHeight + (dlg.guide ? 40 : 56)
        radius: 20
        color: "transparent"
        scale: dlg.open ? 1 : 0.96
        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        DialogSurface {}

        Column {
            id: content
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: dlg.guide ? 22 : 28 }
            spacing: 0
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !dlg.guide
                width: 64; height: 64; radius: 15
                color: Theme.solidButton
                SfIcon { anchors.centerIn: parent; width: 36; height: 36; name: dlg.icon; color: Theme.solidButtonText }
            }
            Text { width: parent.width; topPadding: dlg.guide ? 0 : 18; horizontalAlignment: Text.AlignHCenter; text: dlg.title; font.family: Theme.fontDisplay; font.pixelSize: 21; font.weight: Font.Bold; color: Theme.textPrimary; wrapMode: Text.WordWrap }
            Text { width: parent.width; topPadding: 8; bottomPadding: dlg.guide ? 14 : 22; horizontalAlignment: Text.AlignHCenter; text: dlg.body; font.family: Theme.fontFamily; font.pixelSize: 13; lineHeight: 1.2; color: Theme.textSecondary; wrapMode: Text.WordWrap }
            Loader { width: parent.width; active: dlg.visible; sourceComponent: dlg.guide; visible: dlg.guide !== null; height: item ? item.implicitHeight : 0 }
            Item { width: 1; height: 18; visible: dlg.guide !== null }
            PillButton { width: parent.width; height: 42; text: dlg.primaryText; onClicked: dlg.accepted() }
            Item { width: 1; height: 8; visible: dlg.secondaryText.length > 0 }
            PillButton { visible: dlg.secondaryText.length > 0; width: parent.width; height: 38; text: dlg.secondaryText; fill: "transparent"; textColor: Theme.textSecondary; onClicked: dlg.secondary() }
        }
    }
}
