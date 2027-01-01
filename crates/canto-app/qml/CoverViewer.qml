import QtQuick

// A cover in full size, to look at or to keep
Item {
    id: viewer
    property bool open: false
    property string url: ""
    property string title: ""
    signal closeRequested()
    signal saveRequested(string url)
    // Apple serves any size up to the original
    function sized(px) { return url.replace(/\/\d+x\d+[a-zA-Z0-9.-]*\.(jpg|png|webp)$/, "/" + px + "x" + px + "bb.jpg") }

    visible: opacity > 0.01
    enabled: open
    opacity: open ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.55); MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: viewer.closeRequested() } }
    Column {
        anchors.centerIn: parent
        spacing: 18
        scale: viewer.open ? 1 : 0.94
        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Item {
            width: Math.round(Math.min(viewer.width - 120, viewer.height - 170, 900)); height: width
            RoundedImage { anchors.fill: parent; radius: 12; source: viewer.url } // at once, until the large one is here
            RoundedImage { anchors.fill: parent; radius: 12; source: viewer.open ? viewer.sized(1200) : ""; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } }
            MouseArea { anchors.fill: parent }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            PillButton { text: qsTr("Save Cover…"); icon: "import"; fill: "#FFFFFF"; textColor: "#000000"; onClicked: viewer.saveRequested(viewer.sized(3000)) }
            PillButton { text: qsTr("Close"); height: 34; plain: true; fill: Qt.rgba(1, 1, 1, 0.18); textColor: "#FFFFFF"; onClicked: viewer.closeRequested() }
        }
    }
}
