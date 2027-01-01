import QtQuick

// Page background in a cover's color. It fades in from the neutral canvas on every visit, never
// from the color of the page shown before. Call enter() when the page becomes visible.
Rectangle {
    id: paper
    property var tint: null // Theme.pageTint(...) or null
    readonly property color goal: tint ? tint.bg : Theme.alpha(Theme.bgCanvas, 0)
    z: -1
    anchors.fill: parent
    color: goal
    Behavior on color { id: fade; ColorAnimation { duration: 260 } }
    function enter() {
        fade.enabled = false
        color = Theme.alpha(Theme.bgCanvas, 0)
        fade.enabled = true
        color = Qt.binding(function() { return paper.goal })
    }
}
