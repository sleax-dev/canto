import QtQuick
import QtQuick.Layouts

// Bring music over through Apple's own transfer page: signing in to the other service happens there
Item {
    id: dlg
    property bool open: false
    property bool signedIn: false
    property string storefront: "tr"
    property bool waiting: false
    signal closeRequested()
    signal signInRequested()
    signal opened()

    onOpenChanged: if (open) waiting = false
    function transfer() { waiting = true; opened(); Qt.openUrlExternally("https://music.apple.com/" + storefront + "/transfer-music") }

    visible: opacity > 0.01
    enabled: open // no second click while fading out
    opacity: open ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    Rectangle { anchors.fill: parent; color: Theme.scrim; MouseArea { anchors.fill: parent } }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(540, parent.width - 48)
        height: body.implicitHeight + 44
        radius: 18
        color: "transparent"
        DialogSurface {}

        ColumnLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 22 }
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Label0 { text: qsTr("Import your music"); font.pixelSize: 20; font.weight: Font.Bold; color: Theme.textPrimary }
                IconButton { Layout.preferredWidth: 28; Layout.preferredHeight: 28; icon: "close"; label: qsTr("Close"); iconSize: 13; iconColor: Theme.textSecondary; onClicked: dlg.closeRequested() }
            }
            RowLayout {
                visible: dlg.signedIn
                Layout.fillWidth: true
                spacing: 10
                Source { title: qsTr("Import from Spotify"); note: qsTr("Sign in, choose, done"); onClicked: dlg.transfer() }
                Source { title: qsTr("Import from YouTube"); note: qsTr("Sign in, choose, done"); onClicked: dlg.transfer() }
            }
            Label0 {
                text: !dlg.signedIn ? qsTr("Imported music goes into your Apple Music library. Sign in with your Apple Account first.")
                    : dlg.waiting ? qsTr("Apple's transfer page is open in your browser. Pick your service, sign in and add the music to your library. It will be here when you return to Canto.")
                    : qsTr("Opens Apple's own transfer page in your browser. Requires an Apple Music subscription.")
            }
            PillButton { visible: !dlg.signedIn; text: qsTr("Sign in with Apple"); onClicked: dlg.signInRequested() }
        }
    }

    component Label0: Text { Layout.fillWidth: true; font.family: Theme.fontFamily; font.pixelSize: 13; lineHeight: 1.15; color: Theme.textSecondary; wrapMode: Text.WordWrap }
    component Source: Rectangle {
        property string title: ""
        property string note: ""
        signal clicked()
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: 74
        radius: 12
        color: hot.containsMouse ? Theme.bgSurface2 : Theme.bgSurface1; border.width: 1; border.color: Theme.hairline
        Text { x: 14; y: 14; text: parent.title; font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold; color: Theme.textPrimary }
        Text { x: 14; y: 36; width: parent.width - 28; text: parent.note; font.family: Theme.fontFamily; font.pixelSize: 12; color: Theme.textSecondary; wrapMode: Text.WordWrap; maximumLineCount: 2 }
        MouseArea { id: hot; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }
}
