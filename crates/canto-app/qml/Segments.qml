import QtQuick

// A few choices side by side, as in macOS: a capsule whose light part glides to the chosen one
Rectangle {
    id: seg
    property var options: [] // [[value, label]]
    property string value: ""
    signal picked(string value)
    readonly property Item chosen: {
        for (var i = 0; i < choices.count; i++) if (options[i] && options[i][0] === value) return choices.itemAt(i)
        return null
    }
    implicitWidth: segRow.implicitWidth + 4; implicitHeight: 28
    radius: 14
    color: Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.07)
    Rectangle {
        id: light
        property bool settled: false // no gliding in from the left when the page opens
        visible: seg.chosen !== null
        x: segRow.x + (seg.chosen ? seg.chosen.x : 0); y: 2
        width: seg.chosen ? seg.chosen.width : 0; height: 24; radius: 12
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.24) : "#FFFFFF"
        border.width: Theme.dark ? 0 : 1; border.color: Qt.rgba(0, 0, 0, 0.06)
        Behavior on x { enabled: light.settled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: light.settled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Timer { running: seg.visible; interval: 300; onTriggered: light.settled = true }
    }
    Row {
        id: segRow
        anchors.centerIn: parent
        Repeater {
            id: choices
            model: seg.options
            Item {
                readonly property bool on: seg.value === modelData[0]
                width: segText.implicitWidth + 24; height: 24
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData[1]
                Accessible.checked: on
                Text { id: segText; anchors.centerIn: parent; text: modelData[1]; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium; color: parent.on || segArea.containsMouse ? Theme.textPrimary : Theme.textSecondary }
                MouseArea { id: segArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!parent.on) seg.picked(modelData[0]) }
            }
        }
    }
}
