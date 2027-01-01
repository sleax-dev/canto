import QtQuick

// The one surface under every dialog: blurred page, tinted like the page or the playing song.
// Put it first inside the dialog's card.
BlurPanel {
    anchors.fill: parent
    backdropSource: Theme.backdrop
    radius: parent.radius
    tintColor: Theme.surfaceTint
    borderColor: Theme.hairlineStrong
    MouseArea { anchors.fill: parent }
}
