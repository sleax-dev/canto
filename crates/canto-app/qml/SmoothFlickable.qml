import QtQuick

// Scrolling page with the app's shared scroll feel (SmoothScroll)
Flickable {
    id: page
    contentWidth: width
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    function scrollToTop() { scroll.to(0) }
    function scrollToBottom() { scroll.to(contentHeight) }
    SmoothScroll { id: scroll; flick: page }
}
