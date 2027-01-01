import QtQuick
import QtQuick.Layouts

// Name, order and songs of one playlist. Nothing is changed before Save.
Item {
    id: editor
    property bool open: false
    property var playlist: ({})
    property var tracks: []
    property bool loading: false
    signal closeRequested()
    signal saved(string name, var shown, var wanted)

    property var rows: []
    property var shown: []
    function load() {
        rows = tracks.slice()
        shown = tracks.map(function(t) { return t.id })
    }
    onOpenChanged: if (open) { nameField.text = playlist.name || ""; load() }
    // The songs can arrive after the window has opened
    onTracksChanged: if (open && !loading && !shown.length) load()

    visible: opacity > 0.01
    enabled: open
    opacity: open ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Rectangle { anchors.fill: parent; color: Theme.scrim; MouseArea { anchors.fill: parent } }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(560, parent.width - 48)
        height: Math.min(640, parent.height - 48)
        radius: 14
        color: "transparent"
        scale: editor.open ? 1 : 0.97
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        DialogSurface {}

        ColumnLayout {
            anchors { fill: parent; margins: 22 }
            spacing: 14
            Text { text: qsTr("Edit Playlist"); font.family: Theme.fontDisplay; font.pixelSize: 20; font.weight: Font.Bold; color: Theme.textPrimary }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: 8
                color: Theme.fieldBg
                border.width: 1; border.color: nameField.activeFocus ? Theme.controlTint : Theme.hairlineStrong
                TextInput {
                    id: nameField
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true; selectByMouse: true; maximumLength: 100
                    font.family: Theme.fontFamily; font.pixelSize: 14; color: Theme.textPrimary
                    Accessible.name: qsTr("Name")
                }
            }
            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: editor.rows
                boundsBehavior: Flickable.StopAtBounds
                SmoothScroll { flick: list; place: editor.playlist.id || "" }
                DragSort {
                    id: order
                    view: list
                    rowHeight: 52
                    count: editor.rows.length
                    onMoved: function(a, b) { var r = editor.rows.slice(); r.splice(b, 0, r.splice(a, 1)[0]); editor.rows = r }
                }
                delegate: Item {
                    id: songRow
                    width: list.width; height: 52
                    z: order.from === index ? 2 : 0
                    Rectangle {
                        width: parent.width - 8; height: 50; radius: 8
                        y: order.shift(index)
                        Behavior on y { enabled: order.active && order.from !== index; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        color: order.from === index ? Theme.popupHover : hover.hovered ? Theme.bgHover : "transparent"
                        HoverHandler { id: hover }
                        RowLayout {
                            anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                            spacing: 10
                            RoundedImage { Layout.preferredWidth: 38; Layout.preferredHeight: 38; radius: 5; source: modelData.artworkUrl || "" }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text { Layout.fillWidth: true; text: modelData.title || ""; font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary; elide: Text.ElideRight }
                                Text { Layout.fillWidth: true; text: modelData.artist || ""; font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; elide: Text.ElideRight }
                            }
                            IconButton { Layout.preferredWidth: 28; Layout.preferredHeight: 28; icon: "close"; iconSize: 11; iconColor: Theme.textSecondary; label: qsTr("Remove"); onClicked: { var r = editor.rows.slice(); r.splice(index, 1); editor.rows = r } }
                            DragHandle { sorter: order; row: songRow; index: songRow.index }
                        }
                    }
                    required property int index
                    required property var modelData
                }
                Text {
                    anchors.centerIn: parent
                    visible: !editor.rows.length
                    text: editor.loading ? qsTr("Loading…") : qsTr("This playlist has no songs yet.")
                    font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textSecondary
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text { Layout.fillWidth: true; text: qsTr("%n song(s)", "", editor.rows.length); font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary }
                PillButton { plain: true; text: qsTr("Cancel"); onClicked: editor.closeRequested() }
                PillButton {
                    enabled: nameField.text.trim().length > 0
                    text: qsTr("Save")
                    onClicked: editor.saved(nameField.text.trim(), editor.shown, editor.rows.map(function(t) { return t.id }))
                }
            }
        }
    }
}
